import 'package:flutter/material.dart';
import 'activity_hub.dart';
import '../l10n.dart';

/// Practice tab: free practice with no pass/fail, grouped by skill.
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key});
  @override
  Widget build(BuildContext context) => ActivityHub(
        color: const Color(0xFF13A89E),
        icon: Icons.fitness_center_rounded,
        title: t('practice.abhyaasa'),
        subtitle: t('practice.practice'),
        intro: t('practice.warmUpAndBuildSpeed'),
        groups: [
          (t('practice.writingPractice'), [
            HubItem('RoughPad', '📝', t('practice.roughPad'), t('practice.raphPaida'), t('practice.freeDrawingBoardToTry'), const Color(0xFF8D6E63)),
            HubItem('RandomDrill', '🎲', t('practice.randomDrill'), t('practice.abhyaasaDrila'), t('practice.mixedLettersOneAfterAnother'), const Color(0xFF00897B)),
            HubItem('RandomLetter', '🔀', t('practice.randomLetter'), t('practice.yadricchhikAkshar'), t('practice.writeARandomLetterFromMemory'), const Color(0xFF6E4EDF)),
            HubItem('SpeedChallenge', '⚡', t('practice.speedChallenge'), t('practice.gatiChunautii'), t('practice.writeAsManyLettersAs'), const Color(0xFFE53935)),
            HubItem('Dictation', '🎧', t('practice.dictation'), t('practice.shrutalekha'), t('practice.listenThenWriteWhatYou'), const Color(0xFF1565C0)),
            HubItem('LetterComparison', '⚖️', t('practice.letterComparison'), t('practice.aksharaTulanaa'), t('practice.tellLookAlikeLettersApart'), const Color(0xFFF57C00)),
            HubItem('MatraNameCard', '🪪', t('practice.writeMyName'), t('practice.apanaaNaama'), t('practice.traceYourNameInHindi'), const Color(0xFFE65100)),
            HubItem('ConjunctPractice', '🔗', t('practice.conjuncts'), t('practice.snyuktaAkshara'), t('practice.joinedLettersLikeAnd'), const Color(0xFFC62828)),
          ]),
          (t('practice.readingSpeakingPractice'), [
            HubItem('Flashcards', '🃏', t('practice.flashcards'), t('practice.phlaishakaarda'), t('practice.flipCardsToLearnNew'), const Color(0xFF2E7D32)),
            HubItem('WordSpeedReading', '🏃', t('practice.speedReading'), t('practice.tejiiSePadhnaa'), t('practice.readWordsFastAndPick'), const Color(0xFFF57C00)),
            HubItem('PronunciationCoach', '🎤', t('practice.pronunciationCoach'), t('practice.uchchaaranaKocha'), t('practice.sayItOutLoudAnd'), const Color(0xFF00897B)),
            HubItem('WordBuilder', '🧩', t('practice.wordBuilder'), t('practice.shabdaNirmaana'), t('practice.buildWordsFromLetterBlocks'), const Color(0xFF00897B)),
            HubItem('VocabCategory', '🎨', t('practice.vocabulary'), t('practice.shabdaavalii'), t('practice.coloursAnimalsFamilyAndMore'), const Color(0xFFC62828)),
          ]),
        ],
      );
}
