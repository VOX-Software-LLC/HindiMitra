import 'dart:async';
import 'package:flutter/material.dart';
import '../services/speech_service.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import '../l10n.dart';

/// Very slow / Slow / Normal / Fast buttons for the listening voice. The
/// choice is shared by every listening activity and remembered; tapping a
/// speed plays [previewText] at that speed so the difference is heard at once.
class VoiceSpeedPicker extends StatefulWidget {
  final String? previewText;
  final bool compact;
  const VoiceSpeedPicker({super.key, this.previewText, this.compact = false});
  @override
  State<VoiceSpeedPicker> createState() => _VoiceSpeedPickerState();
}

class _VoiceSpeedPickerState extends State<VoiceSpeedPicker> {
  double speed = VoiceSpeed.value;
  StreamSubscription<double>? _sub;

  @override
  void initState() {
    super.initState();
    VoiceSpeed.load().then((v) { if (mounted) setState(() => speed = v); });
    _sub = VoiceSpeed.changes.stream.listen((v) { if (mounted) setState(() => speed = v); });
  }

  @override
  void dispose() { _sub?.cancel(); super.dispose(); }

  Future<void> _pick(double v) async {
    await VoiceSpeed.set(v);
    final t = widget.previewText;
    if (t != null && t.isNotEmpty) {
      await stopSpeaking();
      speakHindiPaced(t, speed: v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Icon(Icons.speed_rounded, size: 18, color: AppColors.textSecondary), const SizedBox(width: 6),
        Flexible(child: Text(t('voiceSpeedPicker.voiceSpeed'), style: Fonts.body(14, w: FontWeight.w800, color: AppColors.textPrimary))),
      ]),
      const SizedBox(height: Sp.sm),
      Row(children: [
        for (final (v, label, icon) in VoiceSpeed.presets) Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Semantics(button: true, selected: speed == v, label: t('voiceSpeedPicker.voiceSpeed2', {'label': label}), child: GestureDetector(
            onTap: () => _pick(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(vertical: compact ? 6 : Sp.sm),
              decoration: BoxDecoration(
                color: speed == v ? AppColors.primary : AppColors.background, borderRadius: BorderRadius.circular(Rad.md),
                border: Border.all(color: speed == v ? AppColors.primary : AppColors.border),
                boxShadow: speed == v ? toyShadow(AppColors.primaryDark, 3) : null),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(icon, style: TextStyle(fontSize: compact ? 15 : 18)),
                Text(label, textAlign: TextAlign.center, style: Fonts.body(11.5, w: FontWeight.w800,
                    color: speed == v ? AppColors.textOnPrimary : AppColors.textSecondary)),
              ]),
            ),
          )),
        )),
      ]),
    ]);
  }
}
