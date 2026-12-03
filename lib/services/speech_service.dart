import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/audio_qa.dart';
import '../data/models.dart';
import '../data/voice_clips.dart';
import '../l10n.dart';

/// Bundled recordings first, device voice as the fallback.
///
/// Speed: every Hindi word and sentence follows the learner's [VoiceSpeed]
/// (Settings, Story Reading, Dictation). A caller's `rate` only nudges it —
/// 0.6 means "exactly the learner's speed", 0.5 a little slower, 0.8 a
/// little faster — and it is never faster than natural speech.
///
/// Lag: the engine is set up once (an offline Hindi voice is preferred over
/// one that needs the internet), and language / speed are only sent again
/// when they actually change, so tapping a word speaks it at once.
class SpeechService {
  static final AudioPlayer _player = AudioPlayer();
  static final FlutterTts _tts = FlutterTts();
  static Future<void>? _ready;
  /// Mirrors the Profile "Sound" setting; when true nothing is played.
  static bool muted = false;
  /// Mirrors the Profile "Voice" setting: 'female' or 'male'.
  static String voice = 'female';

  static String? _lang;
  static double? _rate;
  static Map<String, String>? _hindiVoice;
  static double _clipRate = 1.0;

  static Future<void> init() => _ready ??= _setUp();

  static Future<void> _setUp() async {
    await VoiceSpeed.load();
    try {
      await _player.setReleaseMode(ReleaseMode.stop); // keep the player ready between clips
    } catch (_) {}
    try {
      await _tts.setPitch(1.0);
      await _tts.setLanguage('hi-IN');
      _lang = 'hi-IN';
      _hindiVoice = await _bestHindiVoice();
      if (_hindiVoice != null) await _tts.setVoice(_hindiVoice!);
    } catch (_) {}
  }

  /// The installed Hindi voice that works offline, best quality first
  /// (network voices stall while they fetch audio).
  static Future<Map<String, String>?> _bestHindiVoice() async {
    try {
      final all = await _tts.getVoices;
      final hindi = [
        for (final v in (all is List ? all : const []))
          if (v is Map && '${v['locale']}'.toLowerCase().replaceAll('_', '-').startsWith('hi') &&
              !'${v['features']}'.contains('notInstalled'))
            v,
      ];
      if (hindi.isEmpty) return null;
      int score(Map v) {
        final name = '${v['name']}'.toLowerCase(), net = '${v['network_required']}';
        var s = 0;
        if (net == '0' || name.contains('local')) s += 4;
        if (net == '1' || name.contains('network')) s -= 4;
        s += switch ('${v['quality']}') { 'very high' => 2, 'high' => 1, _ => 0 };
        return s;
      }
      hindi.sort((a, b) => score(b).compareTo(score(a)));
      return {'name': '${hindi.first['name']}', 'locale': '${hindi.first['locale']}'};
    } catch (_) {
      return null;
    }
  }

  /// Device-voice rate for [pace] × natural speech (Android and iOS count 0.5
  /// as natural, the web 1.0).
  static double _deviceRate(double pace) => (kIsWeb ? 1.0 : 0.5) * pace;

  /// Hindi pace for a caller's [rate]: the learner's speed, nudged.
  static double hindiPace(double rate) => (VoiceSpeed.value * rate / 0.6).clamp(0.3, 1.0);

  /// Sends language and speed to the engine only when they change.
  static Future<void> _use(String lang, double pace) async {
    await init();
    if (_lang != lang) {
      await _tts.setLanguage(lang);
      if (lang == 'hi-IN' && _hindiVoice != null) await _tts.setVoice(_hindiVoice!);
      _lang = lang;
    }
    final r = _deviceRate(pace);
    if (_rate != r) {
      await _tts.setSpeechRate(r);
      _rate = r;
    }
  }

  static bool? _hasHindi;

  /// Whether the device has a Hindi voice (checked once).
  static Future<bool> _hasHindiVoice() async {
    if (_hasHindi != null) return _hasHindi!;
    try {
      await init();
      _hasHindi = (await _tts.isLanguageAvailable('hi-IN')) == true;
    } catch (_) {
      _hasHindi = false;
    }
    return _hasHindi!;
  }

  /// Plays a bundled clip at [rate] × its recorded speed. The device voice is
  /// silenced first so the two never talk over each other.
  static Future<void> _playClip(String asset, {double rate = 1.0}) async {
    unawaited(_tts.stop().catchError((_) => null));
    await _player.stop();
    await _player.play(AssetSource(asset));
    // Android applies a playback speed only once the clip is playing.
    if (rate != 1.0 || _clipRate != 1.0) {
      await _player.setPlaybackRate(rate);
      _clipRate = rate;
    }
  }

  static String _letterClip(String id) =>
      'audio/${voiceGenders.contains(voice) ? voice : voiceGenders.first}/$id.wav';

  /// Plays the recording of [text] when there is one. Letters keep their
  /// recorded pace; words and sentences follow [pace].
  static Future<bool> _tryBundled(String text, {double pace = 1.0, double? letterRate}) async {
    if (muted) return true; // pretend it played so callers skip the TTS fallback
    try {
      final id = AppData.audioTextToId[text];
      if (id == null || !AppData.audioIds.contains(id)) return false;
      // A clip that failed QA: use the device voice instead when there is one.
      if (audioClipsFailedQa.contains(id) && await _hasHindiVoice()) {
        await _speak(text, 'hi-IN', letterRate ?? pace);
        return true;
      }
      // Letters have a male and a female recording; [letterRate] slows them when given.
      if (voiceLetterId(id) != null) {
        await _playClip(_letterClip(id), rate: letterRate ?? 1.0);
        return true;
      }
      await _playClip('audio/$id.mp3', rate: pace.clamp(0.5, 1.0));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Plays the "क से …" example recording for [letter] in the chosen voice;
  /// false when there is none for it.
  static Future<bool> _tryVoiceExample(String letter, {double rate = 1.0}) async {
    if (muted) return true;
    try {
      final lid = voiceLetterId(AppData.audioTextToId[letter] ?? '');
      if (lid == null || !voiceExampleLetterIds.contains(lid)) return false;
      await _playClip(_letterClip('example_$lid'), rate: rate);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Speaks [text] with the device voice at [pace] × natural speech.
  static Future<void> _speak(String text, String lang, double pace) async {
    if (muted) return;
    try {
      if (_player.state == PlayerState.playing) await _player.stop();
      await _use(lang, pace);
      await _tts.speak(text);
    } catch (_) {}
  }
}

/// Speaks a Hindi word or sentence at the learner's speed (see
/// [SpeechService.hindiPace] for [rate]).
Future<void> speakHindi(String text, {double rate = 0.55}) async {
  final pace = SpeechService.hindiPace(rate);
  if (await SpeechService._tryBundled(text, pace: pace)) return;
  await SpeechService._speak(text, 'hi-IN', pace);
}

Future<void> speakLetterSlow(String text) async {
  if (await SpeechService._tryBundled(text)) return;
  await SpeechService._speak(text, 'hi-IN', SpeechService.hindiPace(0.45));
}

/// Plays one letter clearly for listening quizzes: its recording slowed down
/// (more when [slow]) so short letters like क and ख are easy to tell apart,
/// falling back to a slow device voice.
Future<void> speakLetterClear(String letter, {bool slow = false}) async {
  if (SpeechService.muted) return;
  try {
    final id = AppData.audioTextToId[letter];
    if (id != null && AppData.audioIds.contains(id) && voiceLetterId(id) != null) {
      await SpeechService._playClip(SpeechService._letterClip(id), rate: slow ? 0.6 : 0.8);
      return;
    }
  } catch (_) {}
  await SpeechService._speak(letter, 'hi-IN', slow ? 0.3 : 0.4);
}

void speakEnglish(String text) {
  SpeechService._speak(text, 'en-US', 0.9);
}

Future<void> speakLetterWithGuide(String letter, String pronunciation, [String? exampleWord]) async {
  // The letter and its example always use the same slow pace, so the second
  // press sounds like the first.
  final pace = SpeechService.hindiPace(0.55);
  final played = await SpeechService._tryBundled(letter, letterRate: pace.clamp(0.5, 1.0));
  if (played) {
    if (exampleWord != null && !letterWithoutSpokenExample.contains(letter)) {
      Timer(const Duration(milliseconds: 800), () async {
        if (await SpeechService._tryVoiceExample(letter, rate: pace.clamp(0.5, 1.0))) return;
        await SpeechService._speak(_letterExamplePhrase(letter, exampleWord), 'hi-IN', pace);
      });
    }
  } else {
    await SpeechService._speak(letter, 'hi-IN', SpeechService.hindiPace(0.45));
    if (exampleWord != null && !letterWithoutSpokenExample.contains(letter)) {
      Timer(const Duration(milliseconds: 1200),
          () => SpeechService._speak(_letterExamplePhrase(letter, exampleWord), 'hi-IN', pace));
    }
  }
}

/// "क क से कबूतर": the letter, said again, then से and its example word, the
/// way a primer reads it. Used when there is no recording of the whole phrase.
String _letterExamplePhrase(String letter, String example) => '$letter $letter से $example';

/// Time between syllables in [speakSyllables]: slower voices need longer
/// gaps so syllables never run into each other. Screens that highlight each
/// syllable use the same gap to stay in step with the voice.
Duration syllableGap({int delayMs = 500}) =>
    Duration(milliseconds: (delayMs * 0.6 / SpeechService.hindiPace(0.5)).round());

void speakSyllables(List<String> syllables, {int delayMs = 500}) {
  final pace = SpeechService.hindiPace(0.5);
  final gap = syllableGap(delayMs: delayMs);
  for (int i = 0; i < syllables.length; i++) {
    Timer(gap * i, () async {
      if (!await SpeechService._tryBundled(syllables[i], pace: pace)) {
        SpeechService._speak(syllables[i], 'hi-IN', pace);
      }
    });
  }
}

/// Speaks [text] at [speed] times a natural speaking pace and completes when
/// it has finished — so callers can read a story sentence by sentence. A
/// recorded clip is used when there is one, played at the same speed. Never
/// takes longer than a generous estimate, in case a voice never reports that
/// it finished.
Future<void> speakHindiPaced(String text, {double speed = 0.8}) async {
  if (SpeechService.muted || text.trim().isEmpty) return;
  final estimate = Duration(milliseconds: (900 + text.runes.length * 140 / speed.clamp(0.25, 2.0)).round());
  Future<void> run() async {
    final id = AppData.audioTextToId[text];
    final failedQa = id != null && audioClipsFailedQa.contains(id) && await SpeechService._hasHindiVoice();
    if (id != null && AppData.audioIds.contains(id) && !failedQa) {
      final asset = voiceLetterId(id) != null ? SpeechService._letterClip(id) : 'audio/$id.mp3';
      try {
        final done = SpeechService._player.onPlayerComplete.first;
        await SpeechService._playClip(asset, rate: speed.clamp(0.25, 2.0));
        await done;
        return;
      } catch (_) {}
    }
    try {
      final tts = SpeechService._tts;
      if (SpeechService._player.state == PlayerState.playing) await SpeechService._player.stop();
      await SpeechService._use('hi-IN', speed);
      await tts.awaitSpeakCompletion(true);
      try {
        await tts.speak(text);
      } finally {
        await tts.awaitSpeakCompletion(false); // the rest of the app speaks fire-and-forget
      }
    } catch (_) {}
  }
  await run().timeout(estimate * 2, onTimeout: () {});
}

/// The learner's voice speed, as a multiple of natural speech, remembered
/// between sessions. Every Hindi voice in the app follows it.
class VoiceSpeed {
  static List<(double, String, String)> get presets => [(0.4, t('speechService.verySlow'), '🐢'), (0.6, t('speechService.slow'), '🚶'), (0.8, t('speechService.normal'), '🙂'), (1.0, t('speechService.fast'), '🐇')];
  static const _key = 'voiceSpeed';
  static double value = 0.6;
  static final changes = StreamController<double>.broadcast();
  static bool _loaded = false;

  static Future<double> load() async {
    if (_loaded) return value;
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getDouble(_key);
      if (v != null && presets.any((e) => e.$1 == v)) value = v;
    } catch (_) {}
    _loaded = true;
    return value;
  }

  static Future<void> set(double v) async {
    value = v;
    changes.add(v);
    try { await (await SharedPreferences.getInstance()).setDouble(_key, v); } catch (_) {}
  }
}

Future<void> stopSpeaking() async {
  try { await SpeechService._tts.stop(); } catch (_) {}
  try { await SpeechService._player.stop(); } catch (_) {}
}

/// Device voice only, skipping bundled audio. Hindi follows the learner's speed.
Future<void> speakDevice(String text, {String lang = 'hi-IN', double rate = 0.8}) =>
    SpeechService._speak(text, lang, lang == 'hi-IN' ? SpeechService.hindiPace(rate) : 0.9);
