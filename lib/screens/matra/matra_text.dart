import '../../l10n.dart';

/// Every instruction and message the matra course shows, in one place so it
/// can be translated without touching the screens. Hindi words and signs
/// shown to the child are passed in as arguments, never translated.
class MT {
  MT._();

  // ── Course & level intro ──
  static String get course => t('matraText.matraCourse');
  static String levelN(int n) => t('matraText.level', {'n': n});
  static String get inThisLevel => t('matraText.signsInThisLevel');
  static String get howItWorks => t('matraText.everyRoundSeeItWrite');
  static String get start => t('matraText.letSGo');
  static String get browseAll => t('matraText.browseAllMatras');
  static String soundsLike(String anchor) => t('matraText.soundsLike', {'anchor': anchor});
  static String get hinglishTip => t('matraText.ifYouReadHinglish');
  static String get parentsCorner => t('matraText.parentSCorner');

  // ── Round steps ──
  static String get stepSee => t('matraText.see');
  static String get stepWrite => t('matraText.write');
  static String get stepUse => t('matraText.use');
  static String round(int i, int n) => t('matraText.roundOf', {'i': i, 'n': n});

  // See
  static String watch(String sign, String base) =>
      t('matraText.watchJoin', {'sign': sign, 'base': base});
  static String get listenFirst => t('matraText.listenCarefully');
  static String get playAgain => t('matraText.hearItAgain');
  static String get myTurn => t('matraText.myTurnToWrite');
  static String get ready => t('matraText.iMReady');

  // Write
  static String writeOnly(String sign, String base) =>
      t('matraText.writeOnlyOnInThe', {'sign': sign, 'base': base});
  static String get writeWhatYouHeard => t('matraText.writeTheSignYouHeard');
  static String get check => t('matraText.check');
  static String get undo => t('matraText.undo');
  static String get clear => t('matraText.clear');
  static String get showMe => t('matraText.showMe');
  static String get checking => t('matraText.checking');
  static String get drawFirst => t('matraText.drawTheSignFirst');
  static String get greatPlace => t('matraText.perfectSpot');
  static String get nearlyShape =>
      t('matraText.rightSpotNowCopyThe');
  static String looksLike(String other) =>
      t('matraText.thatLooksLikeWatchOnce', {'other': other});
  static String get letsMoveOn => t('matraText.goodTryLetSUse');
  static String get useIt => t('matraText.useIt');

  /// The friendly placement hint (instead of a red ✗).
  static String placeHint(String sign, String position) => switch (position) {
        'left' => t('matraText.goesBeforeTheLetter', {'sign': sign}),
        'right' => t('matraText.goesAfterTheLetter', {'sign': sign}),
        'top' => t('matraText.sitsOnTopOfThe', {'sign': sign}),
        _ => t('matraText.hangsBelowTheLetter', {'sign': sign}),
      };
  static String placeName(String position) => switch (position) {
        'left' => t('matraText.before'),
        'right' => t('matraText.after'),
        'top' => t('matraText.onTop'),
        _ => t('matraText.below'),
      };

  // Use
  static String completeWord(String meaning) => t('matraText.completeTheWordFor', {'meaning': meaning});
  static String get tapTheSign => t('matraText.tapTheSignThatFits');
  static String get notThatOne => t('matraText.notThatOneSayThe');
  static String get nextRound => t('matraText.next');
  static String get finish => t('matraText.finish');

  // ── Level games ──
  static String whereGoes(String sign) => t('matraText.whereDoesGo', {'sign': sign});
  static String get shortOrLong => t('matraText.shortOrLongListenAnd');
  static String get shortLabel => t('matraText.short');
  static String get longLabel => t('matraText.long');
  static String get oneOrTwoFlags => t('matraText.oneFlagOrTwoListen');
  static String get oneFlag => t('matraText.oneFlag');
  static String get twoFlags => t('matraText.twoFlags');
  static String matraMaths(String a, String b) => t('matraText.whatDoYouGetFrom', {'a': a, 'b': b});
  static String get whichSignHeard => t('matraText.whichSignDoYouHear');
  static String magicGoal(String fromMeaning, String toMeaning) =>
      t('matraText.changeOneMatraToTurn', {'fromMeaning': fromMeaning, 'toMeaning': toMeaning});
  static String get tapSyllableToChange => t('matraText.tapThePartToChange');
  static String get pickNewSign => t('matraText.whichSignGoesThere');
  static String fixGoal(String meaning) =>
      t('matraText.oneSignIsWrongIn', {'meaning': meaning});
  static String get pickRightSign => t('matraText.pickTheRightSign');
  static String get notThisPart => t('matraText.thatPartIsFineLook');
  static String get listenToWord => t('matraText.listenToTheWord');
  static String timeLeft(int s) => t('matraText.s', {'s': s});
  static String get timesUp => t('matraText.timeSUp');
  static String themeName(String id) => switch (id) {
        'family' => t('matraText.family'),
        'festival' => t('matraText.festivals'),
        _ => t('matraText.food'),
      };
  static String get tryAgainFriendly => t('matraText.almostTryAgain');

  // ── Name card ──
  static String get writeMyName => t('matraText.writeMyName');
  static String get traceYourName => t('matraText.traceYourNameInHindi');
  static String get fixSpelling => t('matraText.wrongSpellingTapYourName');
  static String get noNameYet => t('matraText.addYourNameInYour');
  static String get makeCard => t('matraText.makeMyNameCard');
  static String get share => t('matraText.share');
  static String get shareText => t('matraText.iCanWriteMyName');
  static String matrasIKnow(int n) => t('matraText.iKnowMatras', {'n': n});
  static String get nameCardTitle => t('matraText.myHindiName');
  static String get shareFailed => t('matraText.couldNotShareTakeA');

  // ── Results ──
  static String get levelDone => t('matraText.levelComplete');
  static String get playAgainLevel => t('matraText.playAgain');
  static String get backToMenu => t('matraText.back');
  static String get statRounds => t('matraText.rounds');
  static String get statAccuracy => t('matraText.writing');
  static String get statWritten => t('matraText.signsWritten');
  static String resultMessage(int stars) => switch (stars) {
        3 => t('matraText.matraMasterEverySignIn'),
        2 => t('matraText.greatWorkALittleMore'),
        1 => t('matraText.goodStartPlayAgainTo'),
        _ => t('matraText.everyTryHelpsWatchThe'),
      };

  /// What a parent can do at home for each level (1-10).
  static String parentTip(int level) => switch (level) {
        1 => t('matraText.pointAtAndOnPackets'),
        2 => t('matraText.clapOnceForAShort'),
        3 => t('matraText.drawAndAsFlagsOn'),
        4 => t('matraText.showThatIsJustWith'),
        5 => t('matraText.humTogetherForSayWith'),
        6 => t('matraText.playWordSwapsAtThe'),
        7 => t('matraText.writeAWordWithOne'),
        8 => t('matraText.sayAFamilyWordAloud'),
        9 => t('matraText.shortTimedGamesKeepIt'),
        _ => t('matraText.printOrShareTheName'),
      };
}

/// Speaking speed for a matra's syllable: the short vowels (ि as in "sit",
/// ु as in "put") are said quickly, the long ones (ा, ी, ू, े, ो, ै, ौ) drawn out.
double matraRate(String sign) {
  const short = {'ि', 'ु'};
  const long = {'ा', 'ी', 'ू', 'े', 'ै', 'ो', 'ौ'};
  return short.contains(sign) ? 0.6 : long.contains(sign) ? 0.35 : 0.5;
}
