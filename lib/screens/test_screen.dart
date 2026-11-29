import 'package:flutter/material.dart';
import 'activity_hub.dart';
import '../l10n.dart';

/// Test tab: scored quizzes to check what has been learned.
class TestScreen extends StatelessWidget {
  const TestScreen({super.key});
  @override
  Widget build(BuildContext context) => ActivityHub(
        color: const Color(0xFF6E4EDF),
        icon: Icons.quiz_rounded,
        title: t('test.pariikshaa'),
        subtitle: t('test.testYourself'),
        intro: t('test.eachTestGivesAScore'),
        groups: [
          (t('test.letterTests'), [
            HubItem('MatchingQuiz', '🔤', t('test.letterQuiz'), t('test.aksharaPrashnottarii'), t('test.matchLettersToTheirSounds'), const Color(0xFFE65100)),
            HubItem('LetterSoundQuiz', '🔊', t('test.letterSoundQuiz'), t('test.aksharaDhvani'), t('test.hearASoundFindThe'), const Color(0xFF7B1FA2)),
            HubItem('LetterPairsQuiz', '👯', t('test.letterPairs'), t('test.aksharaJodii'), t('test.orSpotTheRightOne'), const Color(0xFFD32F2F)),
            HubItem('MatraQuiz', 'ा', t('test.matraQuiz'), t('test.maatraaPrashnottarii'), t('test.pickTheRightVowelSign'), const Color(0xFF7B1FA2)),
          ]),
          (t('test.wordTests'), [
            HubItem('PictureMatch', '🖼️', t('test.pictureMatch'), t('test.chitraMilaana'), t('test.matchEachWordToIts'), const Color(0xFFE91E63)),
            HubItem('OddOneOut', '🔎', t('test.oddOneOut'), t('test.alagaShabdaKhojen'), t('test.findTheWordThatDoes'), const Color(0xFF0277BD)),
            HubItem('RhymingWords', '🎵', t('test.rhymingWords'), t('test.tukaantaShabda'), t('test.whichWordsRhyme'), const Color(0xFF6A1B9A)),
            HubItem('FillBlank', '✏️', t('test.fillInTheBlank'), t('test.riktaSthaanaBharen'), t('test.completeTheSentence'), const Color(0xFF5C6BC0)),
            HubItem('Numbers', '🔢', t('test.hindiNumbers'), t('test.hindiiAnka'), t('test.readAndCount'), const Color(0xFFE65100)),
          ]),
        ],
      );
}
