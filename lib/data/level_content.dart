import 'models.dart';

// What the levels of Word Reading and Pronunciation Coach show. The keys are the
// level ids in assets/data/reading_activities.json, and each level has as many
// items as its `count` param. test/level_content_test.dart checks those counts,
// and test/content_qa_test.dart spell-checks the Hindi here.

/// One syllable of a word: its Hindi text and how it sounds.
class ReadingSyl {
  final String text, romanized;
  const ReadingSyl(this.text, this.romanized);
}

/// A word for Word Reading. [difficulty] is easy, medium or hard.
class ReadingWord {
  final String word, meaning, difficulty;
  final List<ReadingSyl> syllables;
  const ReadingWord(this.word, this.meaning, this.syllables, this.difficulty);
}

/// What Word Reading shows when it is opened without a level.
const sampleReadingWords = <ReadingWord>[
  ReadingWord('कमल', 'Lotus', [ReadingSyl('क', 'ka'), ReadingSyl('म', 'ma'), ReadingSyl('ल', 'la')], 'easy'),
  ReadingWord('नमक', 'Salt', [ReadingSyl('न', 'na'), ReadingSyl('म', 'ma'), ReadingSyl('क', 'ka')], 'easy'),
  ReadingWord('घर', 'House', [ReadingSyl('घ', 'gha'), ReadingSyl('र', 'ra')], 'easy'),
  ReadingWord('पानी', 'Water', [ReadingSyl('पा', 'paa'), ReadingSyl('नी', 'nee')], 'easy'),
  ReadingWord('खरगोश', 'Rabbit', [ReadingSyl('ख', 'kha'), ReadingSyl('र', 'ra'), ReadingSyl('गो', 'go'), ReadingSyl('श', 'sha')], 'medium'),
  ReadingWord('तरबूज', 'Watermelon', [ReadingSyl('त', 'ta'), ReadingSyl('र', 'ra'), ReadingSyl('बू', 'boo'), ReadingSyl('ज', 'ja')], 'medium'),
  ReadingWord('किताब', 'Book', [ReadingSyl('कि', 'ki'), ReadingSyl('ता', 'taa'), ReadingSyl('ब', 'ba')], 'medium'),
  ReadingWord('सपेरा', 'Snake charmer', [ReadingSyl('स', 'sa'), ReadingSyl('पे', 'pe'), ReadingSyl('रा', 'raa')], 'medium'),
  ReadingWord('हाथी', 'Elephant', [ReadingSyl('हा', 'haa'), ReadingSyl('थी', 'thee')], 'easy'),
  ReadingWord('मछली', 'Fish', [ReadingSyl('म', 'ma'), ReadingSyl('छ', 'chha'), ReadingSyl('ली', 'lee')], 'medium'),
  ReadingWord('तितली', 'Butterfly', [ReadingSyl('ति', 'ti'), ReadingSyl('त', 'ta'), ReadingSyl('ली', 'lee')], 'medium'),
  ReadingWord('चम्मच', 'Spoon', [ReadingSyl('च', 'cha'), ReadingSyl('म्म', 'mma'), ReadingSyl('च', 'cha')], 'hard'),
];

/// The words each Word Reading level reads, in order.
const wordReadingLevels = <String, List<ReadingWord>>{
  // wr01 Two Syllables
  'wr01': [
    ReadingWord('नल', 'Tap', [ReadingSyl('न', 'na'), ReadingSyl('ल', 'la')], 'easy'),
    ReadingWord('घर', 'House', [ReadingSyl('घ', 'gha'), ReadingSyl('र', 'ra')], 'easy'),
    ReadingWord('दीप', 'Lamp', [ReadingSyl('दी', 'dee'), ReadingSyl('प', 'pa')], 'easy'),
    ReadingWord('बस', 'Bus', [ReadingSyl('ब', 'ba'), ReadingSyl('स', 'sa')], 'easy'),
    ReadingWord('दवा', 'Medicine', [ReadingSyl('द', 'da'), ReadingSyl('वा', 'vaa')], 'easy'),
  ],
  // wr02 Three Syllables
  'wr02': [
    ReadingWord('कमल', 'Lotus', [ReadingSyl('क', 'ka'), ReadingSyl('म', 'ma'), ReadingSyl('ल', 'la')], 'easy'),
    ReadingWord('नमक', 'Salt', [ReadingSyl('न', 'na'), ReadingSyl('म', 'ma'), ReadingSyl('क', 'ka')], 'easy'),
    ReadingWord('कलम', 'Pen', [ReadingSyl('क', 'ka'), ReadingSyl('ल', 'la'), ReadingSyl('म', 'ma')], 'easy'),
    ReadingWord('पतंग', 'Kite', [ReadingSyl('प', 'pa'), ReadingSyl('तं', 'tang'), ReadingSyl('ग', 'ga')], 'easy'),
    ReadingWord('बगीचा', 'Garden', [ReadingSyl('ब', 'ba'), ReadingSyl('गी', 'gee'), ReadingSyl('चा', 'chaa')], 'easy'),
  ],
  // wr03 Animal Words
  'wr03': [
    ReadingWord('हाथी', 'Elephant', [ReadingSyl('हा', 'haa'), ReadingSyl('थी', 'thee')], 'easy'),
    ReadingWord('शेर', 'Lion', [ReadingSyl('शे', 'she'), ReadingSyl('र', 'ra')], 'easy'),
    ReadingWord('मछली', 'Fish', [ReadingSyl('म', 'ma'), ReadingSyl('छ', 'chha'), ReadingSyl('ली', 'lee')], 'medium'),
    ReadingWord('बंदर', 'Monkey', [ReadingSyl('बं', 'ban'), ReadingSyl('द', 'da'), ReadingSyl('र', 'ra')], 'medium'),
    ReadingWord('खरगोश', 'Rabbit', [ReadingSyl('ख', 'kha'), ReadingSyl('र', 'ra'), ReadingSyl('गो', 'go'), ReadingSyl('श', 'sha')], 'medium'),
  ],
  // wr04 Matra Words: words with vowel signs
  'wr04': [
    ReadingWord('पानी', 'Water', [ReadingSyl('पा', 'paa'), ReadingSyl('नी', 'nee')], 'medium'),
    ReadingWord('किताब', 'Book', [ReadingSyl('कि', 'ki'), ReadingSyl('ता', 'taa'), ReadingSyl('ब', 'ba')], 'medium'),
    ReadingWord('फूल', 'Flower', [ReadingSyl('फू', 'phoo'), ReadingSyl('ल', 'la')], 'medium'),
    ReadingWord('दूध', 'Milk', [ReadingSyl('दू', 'doo'), ReadingSyl('ध', 'dha')], 'medium'),
    ReadingWord('रोटी', 'Bread', [ReadingSyl('रो', 'ro'), ReadingSyl('टी', 'tee')], 'medium'),
    ReadingWord('चाय', 'Tea', [ReadingSyl('चा', 'chaa'), ReadingSyl('य', 'ya')], 'medium'),
  ],
  // wr05 Food & Fruits
  'wr05': [
    ReadingWord('आम', 'Mango', [ReadingSyl('आ', 'aa'), ReadingSyl('म', 'ma')], 'easy'),
    ReadingWord('केला', 'Banana', [ReadingSyl('के', 'ke'), ReadingSyl('ला', 'laa')], 'easy'),
    ReadingWord('सेब', 'Apple', [ReadingSyl('से', 'se'), ReadingSyl('ब', 'ba')], 'easy'),
    ReadingWord('संतरा', 'Orange', [ReadingSyl('सं', 'san'), ReadingSyl('त', 'ta'), ReadingSyl('रा', 'raa')], 'medium'),
    ReadingWord('आलू', 'Potato', [ReadingSyl('आ', 'aa'), ReadingSyl('लू', 'loo')], 'easy'),
    ReadingWord('अंगूर', 'Grapes', [ReadingSyl('अं', 'an'), ReadingSyl('गू', 'goo'), ReadingSyl('र', 'ra')], 'medium'),
  ],
  // wr06 Daily Words: things we use at home every day
  'wr06': [
    ReadingWord('थाली', 'Plate', [ReadingSyl('था', 'thaa'), ReadingSyl('ली', 'lee')], 'easy'),
    ReadingWord('चाबी', 'Key', [ReadingSyl('चा', 'chaa'), ReadingSyl('बी', 'bee')], 'easy'),
    ReadingWord('छाता', 'Umbrella', [ReadingSyl('छा', 'chhaa'), ReadingSyl('ता', 'taa')], 'easy'),
    ReadingWord('साबुन', 'Soap', [ReadingSyl('सा', 'saa'), ReadingSyl('बु', 'bu'), ReadingSyl('न', 'na')], 'medium'),
    ReadingWord('कंघी', 'Comb', [ReadingSyl('कं', 'kan'), ReadingSyl('घी', 'ghee')], 'easy'),
    ReadingWord('टोपी', 'Cap', [ReadingSyl('टो', 'to'), ReadingSyl('पी', 'pee')], 'easy'),
    ReadingWord('तौलिया', 'Towel', [ReadingSyl('तौ', 'tau'), ReadingSyl('लि', 'li'), ReadingSyl('या', 'yaa')], 'medium'),
    ReadingWord('तकिया', 'Pillow', [ReadingSyl('त', 'ta'), ReadingSyl('कि', 'ki'), ReadingSyl('या', 'yaa')], 'medium'),
  ],
  // wr07 Long Words: four syllables each
  'wr07': [
    ReadingWord('तरबूज', 'Watermelon', [ReadingSyl('त', 'ta'), ReadingSyl('र', 'ra'), ReadingSyl('बू', 'boo'), ReadingSyl('ज', 'ja')], 'hard'),
    ReadingWord('अनानास', 'Pineapple', [ReadingSyl('अ', 'a'), ReadingSyl('ना', 'naa'), ReadingSyl('ना', 'naa'), ReadingSyl('स', 'sa')], 'hard'),
    ReadingWord('नाशपाती', 'Pear', [ReadingSyl('ना', 'naa'), ReadingSyl('श', 'sha'), ReadingSyl('पा', 'paa'), ReadingSyl('ती', 'tee')], 'hard'),
    ReadingWord('होशियार', 'Clever', [ReadingSyl('हो', 'ho'), ReadingSyl('शि', 'shi'), ReadingSyl('या', 'yaa'), ReadingSyl('र', 'ra')], 'hard'),
    ReadingWord('अलमारी', 'Cupboard', [ReadingSyl('अ', 'a'), ReadingSyl('ल', 'la'), ReadingSyl('मा', 'maa'), ReadingSyl('री', 'ree')], 'hard'),
    ReadingWord('कबूतर', 'Pigeon', [ReadingSyl('क', 'ka'), ReadingSyl('बू', 'boo'), ReadingSyl('त', 'ta'), ReadingSyl('र', 'ra')], 'hard'),
  ],
  // wr08 Conjunct Words: consonants joined together
  'wr08': [
    ReadingWord('चम्मच', 'Spoon', [ReadingSyl('च', 'cha'), ReadingSyl('म्म', 'mma'), ReadingSyl('च', 'cha')], 'hard'),
    ReadingWord('पत्ता', 'Leaf', [ReadingSyl('प', 'pa'), ReadingSyl('त्ता', 'ttaa')], 'hard'),
    ReadingWord('बच्चा', 'Child', [ReadingSyl('ब', 'ba'), ReadingSyl('च्चा', 'ccha')], 'hard'),
    ReadingWord('मिट्टी', 'Soil', [ReadingSyl('मि', 'mi'), ReadingSyl('ट्टी', 'ttee')], 'hard'),
    ReadingWord('गुब्बारा', 'Balloon', [ReadingSyl('गु', 'gu'), ReadingSyl('ब्बा', 'bba'), ReadingSyl('रा', 'raa')], 'hard'),
    ReadingWord('चप्पल', 'Slipper', [ReadingSyl('च', 'cha'), ReadingSyl('प्प', 'ppa'), ReadingSyl('ल', 'la')], 'hard'),
  ],
  // wr09 No Hints: longer words to read without help
  'wr09': [
    ReadingWord('सपेरा', 'Snake charmer', [ReadingSyl('स', 'sa'), ReadingSyl('पे', 'pe'), ReadingSyl('रा', 'raa')], 'hard'),
    ReadingWord('खिलौना', 'Toy', [ReadingSyl('खि', 'khi'), ReadingSyl('लौ', 'lau'), ReadingSyl('ना', 'naa')], 'hard'),
    ReadingWord('जलेबी', 'Jalebi', [ReadingSyl('ज', 'ja'), ReadingSyl('ले', 'le'), ReadingSyl('बी', 'bee')], 'hard'),
    ReadingWord('बिजली', 'Electricity', [ReadingSyl('बि', 'bi'), ReadingSyl('ज', 'ja'), ReadingSyl('ली', 'lee')], 'hard'),
    ReadingWord('दिवाली', 'Diwali', [ReadingSyl('दि', 'di'), ReadingSyl('वा', 'vaa'), ReadingSyl('ली', 'lee')], 'hard'),
    ReadingWord('गिलास', 'Glass', [ReadingSyl('गि', 'gi'), ReadingSyl('ला', 'laa'), ReadingSyl('स', 'sa')], 'hard'),
    ReadingWord('हरियाली', 'Greenery', [ReadingSyl('ह', 'ha'), ReadingSyl('रि', 'ri'), ReadingSyl('या', 'yaa'), ReadingSyl('ली', 'lee')], 'hard'),
    ReadingWord('सुनहरा', 'Golden', [ReadingSyl('सु', 'su'), ReadingSyl('न', 'na'), ReadingSyl('ह', 'ha'), ReadingSyl('रा', 'raa')], 'hard'),
  ],
  // wr10 Reading Pro: a mix of everything
  'wr10': [
    ReadingWord('मेहनत', 'Hard work', [ReadingSyl('मे', 'me'), ReadingSyl('ह', 'ha'), ReadingSyl('न', 'na'), ReadingSyl('त', 'ta')], 'hard'),
    ReadingWord('इंसान', 'Human', [ReadingSyl('इं', 'in'), ReadingSyl('सा', 'saa'), ReadingSyl('न', 'na')], 'hard'),
    ReadingWord('सितारा', 'Star', [ReadingSyl('सि', 'si'), ReadingSyl('ता', 'taa'), ReadingSyl('रा', 'raa')], 'hard'),
    ReadingWord('रसोई', 'Kitchen', [ReadingSyl('र', 'ra'), ReadingSyl('सो', 'so'), ReadingSyl('ई', 'ee')], 'hard'),
    ReadingWord('हिरन', 'Deer', [ReadingSyl('हि', 'hi'), ReadingSyl('र', 'ra'), ReadingSyl('न', 'na')], 'hard'),
    ReadingWord('डाकिया', 'Postman', [ReadingSyl('डा', 'daa'), ReadingSyl('कि', 'ki'), ReadingSyl('या', 'yaa')], 'hard'),
    ReadingWord('शिक्षक', 'Teacher', [ReadingSyl('शि', 'shi'), ReadingSyl('क्ष', 'ksha'), ReadingSyl('क', 'ka')], 'hard'),
    ReadingWord('विद्यालय', 'School', [ReadingSyl('वि', 'vi'), ReadingSyl('द्या', 'dyaa'), ReadingSyl('ल', 'la'), ReadingSyl('य', 'ya')], 'hard'),
    ReadingWord('मुस्कान', 'Smile', [ReadingSyl('मु', 'mu'), ReadingSyl('स्का', 'ska'), ReadingSyl('न', 'na')], 'hard'),
    ReadingWord('गणित', 'Maths', [ReadingSyl('ग', 'ga'), ReadingSyl('णि', 'ni'), ReadingSyl('त', 'ta')], 'hard'),
  ],
};

/// The letters each letter-pool pronunciation level drills, in order. Their
/// romanization and sound guide come from letters.json.
const pronunciationLetters = <String, List<String>>{
  // pc01 Say Vowels: the first five basic vowels
  'pc01': ['अ', 'आ', 'इ', 'ई', 'उ'],
  // pc02 All Vowels: all 13
  'pc02': ['अ', 'आ', 'इ', 'ई', 'उ', 'ऊ', 'ऋ', 'ए', 'ऐ', 'ओ', 'औ', 'अं', 'अः'],
  // pc03 Easy Consonants: the ka group
  'pc03': ['क', 'ख', 'ग', 'घ', 'ङ'],
  // pc04 Aspirated Sounds: the breathy consonants (ठ and ढ are in pc05)
  'pc04': ['ख', 'घ', 'छ', 'झ', 'थ', 'ध', 'फ', 'भ'],
  // pc05 Retroflex Sounds: tongue curled back
  'pc05': ['ट', 'ठ', 'ड', 'ढ', 'ण', 'ष'],
};

/// The letters Voice Master (pc10) mixes in with its words, twisters and sentences.
const _voiceMasterLetters = ['आ', 'ए', 'ग', 'थ', 'ष'];

/// Items for the levels that practise words, tongue twisters and sentences.
/// Each item has the Hindi, its romanization, a sound guide (or meaning) and a type.
final pronunciationItems = <String, List<Map<String, String>>>{
  'pc06': [
    _item('घर', 'ghar', 'ghar (house)', 'word'),
    _item('नमस्ते', 'namaste', 'na-ma-ste (hello)', 'word'),
    _item('पानी', 'paanee', 'paa-nee (water)', 'word'),
    _item('किताब', 'kitaab', 'ki-taab (book)', 'word'),
    _item('धन्यवाद', 'dhanyavaad', 'dhan-ya-vaad (thank you)', 'word'),
    _item('आम', 'aam', 'aam (mango)', 'word'),
    _item('दूध', 'doodh', 'doodh (milk)', 'word'),
    _item('कमल', 'kamal', 'ka-mal (lotus)', 'word'),
  ],
  'pc07': [
    _item('कच्चा पापड़, पक्का पापड़', 'kachcha papad, pakka papad', 'raw papad, crisp papad', 'tongue twister'),
    _item('पीतल के पतीले में पपीता पीला पीला', 'peetal ke pateele mein papita peela peela', 'a yellow papaya in a brass pot', 'tongue twister'),
    _item('चंदू के चाचा ने चंदू की चाची को चाँदनी चौक में चाँदी के चम्मच से चटनी चटाई', 'Chandu ke chacha ne Chandu ki chachi ko Chandni Chowk mein chaandi ke chammach se chatni chataai', "Chandu's uncle made Chandu's aunt lick chutney with a silver spoon in Chandni Chowk.", 'tongue twister'),
    _item('चौधरी छाछ छानते छाछ में छाछ छान गया', 'Choudhari chhaachh chhaante chhaachh mein chhaachh chhaan gaya', 'Choudhari, straining buttermilk, strained the buttermilk in the buttermilk.', 'tongue twister'),
    _item('फिसलती फिसलन में फिसल कर फिसलनिया फिसल गई', 'Phisalti phisalan mein phisal kar phisalaniya phisal gayi', 'Slipping on the slippery ground, the slippery one slid away.', 'tongue twister'),
  ],
  'pc08': [
    _item('मेरा नाम राम है।', 'Mera naam Ram hai.', 'My name is Ram.', 'sentence'),
    _item('मुझे पानी चाहिए।', 'Mujhe paani chahiye.', 'I need water.', 'sentence'),
    _item('यह मेरी किताब है।', 'Yeh meri kitaab hai.', 'This is my book.', 'sentence'),
    _item('मैं स्कूल जाता हूँ।', 'Main school jaata hoon.', 'I go to school.', 'sentence'),
    _item('आप कैसे हैं?', 'Aap kaise hain?', 'How are you?', 'sentence'),
  ],
  'pc09': [
    _item('सेब', 'seb', 'seb (apple)', 'word'),
    _item('केला', 'kela', 'ke-la (banana)', 'word'),
    _item('आलू', 'aaloo', 'aa-loo (potato)', 'word'),
    _item('रोटी', 'roti', 'ro-ti (bread)', 'word'),
    _item('चाय', 'chaay', 'chaay (tea)', 'word'),
    _item('दवा', 'dawaa', 'da-waa (medicine)', 'word'),
    _item('बस', 'bas', 'bas (bus)', 'word'),
    _item('गाय', 'gaay', 'gaay (cow)', 'word'),
    _item('शेर', 'sher', 'sher (lion)', 'word'),
    _item('हाथी', 'haathi', 'haa-thi (elephant)', 'word'),
    _item('मोर', 'mor', 'mor (peacock)', 'word'),
    _item('फूल', 'phool', 'phool (flower)', 'word'),
    _item('चाँद', 'chaand', 'chaand (moon)', 'word'),
    _item('सूरज', 'sooraj', 'soo-raj (sun)', 'word'),
    _item('तारा', 'taara', 'taa-ra (star)', 'word'),
  ],
};

Map<String, String> _item(String hindi, String romanized, String sound, String type) =>
    {'hindi': hindi, 'romanized': romanized, 'pronunciation': sound, 'type': type};

/// A letter's item, with its romanization and sound guide from letters.json.
Map<String, String> _letterItem(String character) {
  final letter = AppData.allLetters.firstWhere((x) => x.character == character);
  return _item(character, letter.romanized, letter.pronunciation, 'letter');
}

/// The items a pronunciation level drills, in the order its screen shows them,
/// or null for a level this file does not define.
List<Map<String, String>>? pronunciationItemsFor(String levelId) {
  if (levelId == 'pc10') {
    return [
      for (final c in _voiceMasterLetters) _letterItem(c),
      ...pronunciationItems['pc06']!.take(5),
      ...pronunciationItems['pc07']!,
      ...pronunciationItems['pc08']!,
    ];
  }
  final letters = pronunciationLetters[levelId];
  if (letters != null) return [for (final c in letters) _letterItem(c)];
  return pronunciationItems[levelId];
}
