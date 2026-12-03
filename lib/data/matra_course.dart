/// Words for the matra course. Every word is split into blocks (a letter plus
/// its signs counts as one block) and [slot] is the block whose matra the
/// child writes, so the course can show "क _ म" and ask for the missing ा.
class MatraWord {
  final String word, meaning;
  final List<String> units;
  final int slot;
  const MatraWord(this.word, this.meaning, this.units, this.slot);

  /// The block the child completes (की, रा …) and its bare letter (क, र …).
  String get unit => units[slot];
  String get base => units[slot].substring(0, 1);
}

/// Real words for each matra (keyed by [Matra.romanized]). Each word carries
/// one matra only (no other signs, no joined letters, no repeated syllable), and
/// no word appears twice in the course. The block in [MatraWord.slot] is a plain
/// consonant + that matra, so the matra canvas can draw the letter and grade only the sign.
const matraWords = <String, List<MatraWord>>{
  'aa': [
    MatraWord('काम', 'Work', ['का', 'म'], 0), MatraWord('नाम', 'Name', ['ना', 'म'], 0),
    MatraWord('दाल', 'Lentils', ['दा', 'ल'], 0), MatraWord('बाल', 'Hair', ['बा', 'ल'], 0),
    MatraWord('हाथ', 'Hand', ['हा', 'थ'], 0), MatraWord('बात', 'Talk', ['बा', 'त'], 0),
    MatraWord('लाल', 'Red', ['ला', 'ल'], 0), MatraWord('घास', 'Grass', ['घा', 'स'], 0),
  ],
  'i': [
    MatraWord('दिन', 'Day', ['दि', 'न'], 0), MatraWord('दिल', 'Heart', ['दि', 'ल'], 0),
    MatraWord('सिर', 'Head', ['सि', 'र'], 0), MatraWord('हिम', 'Snow', ['हि', 'म'], 0),
    MatraWord('तिल', 'Sesame', ['ति', 'ल'], 0), MatraWord('किरण', 'Ray of light', ['कि', 'र', 'ण'], 0),
  ],
  'ee': [
    MatraWord('नदी', 'River', ['न', 'दी'], 1), MatraWord('खीर', 'Rice pudding', ['खी', 'र'], 0),
    MatraWord('मछली', 'Fish', ['म', 'छ', 'ली'], 2), MatraWord('जीभ', 'Tongue', ['जी', 'भ'], 0),
    MatraWord('तीर', 'Arrow', ['ती', 'र'], 0), MatraWord('बीज', 'Seed', ['बी', 'ज'], 0),
  ],
  'u': [
    MatraWord('तुम', 'You', ['तु', 'म'], 0), MatraWord('पुल', 'Bridge', ['पु', 'ल'], 0),
    MatraWord('चुप', 'Quiet', ['चु', 'प'], 0), MatraWord('सुबह', 'Morning', ['सु', 'ब', 'ह'], 0),
    MatraWord('खुश', 'Happy', ['खु', 'श'], 0), MatraWord('धुन', 'Tune', ['धु', 'न'], 0),
  ],
  'oo': [
    MatraWord('फूल', 'Flower', ['फू', 'ल'], 0), MatraWord('दूध', 'Milk', ['दू', 'ध'], 0),
    MatraWord('सूरज', 'Sun', ['सू', 'र', 'ज'], 0), MatraWord('धूप', 'Sunlight', ['धू', 'प'], 0),
    MatraWord('दूर', 'Far', ['दू', 'र'], 0), MatraWord('खूब', 'Lots', ['खू', 'ब'], 0),
  ],
  'e': [
    MatraWord('सेब', 'Apple', ['से', 'ब'], 0), MatraWord('पेड़', 'Tree', ['पे', 'ड़'], 0),
    MatraWord('मेज', 'Table', ['मे', 'ज'], 0), MatraWord('रेल', 'Train', ['रे', 'ल'], 0),
    MatraWord('देश', 'Country', ['दे', 'श'], 0), MatraWord('केश', 'Hair', ['के', 'श'], 0),
  ],
  'ai': [
    MatraWord('बैल', 'Ox', ['बै', 'ल'], 0), MatraWord('पैर', 'Foot', ['पै', 'र'], 0),
    MatraWord('गैस', 'Gas', ['गै', 'स'], 0), MatraWord('सैर', 'Walk', ['सै', 'र'], 0),
    MatraWord('मैल', 'Dirt', ['मै', 'ल'], 0), MatraWord('कैद', 'Prison', ['कै', 'द'], 0),
  ],
  'o': [
    MatraWord('मोर', 'Peacock', ['मो', 'र'], 0), MatraWord('बोल', 'Speak', ['बो', 'ल'], 0),
    MatraWord('गोल', 'Round', ['गो', 'ल'], 0), MatraWord('चोर', 'Thief', ['चो', 'र'], 0),
    MatraWord('मोम', 'Wax', ['मो', 'म'], 0), MatraWord('सोच', 'Thought', ['सो', 'च'], 0),
  ],
  'au': [
    MatraWord('मौसम', 'Weather', ['मौ', 'स', 'म'], 0), MatraWord('कौन', 'Who', ['कौ', 'न'], 0),
    MatraWord('चौक', 'Square', ['चौ', 'क'], 0), MatraWord('दौड़', 'Race', ['दौ', 'ड़'], 0),
    MatraWord('नौ', 'Nine', ['नौ'], 0), MatraWord('मौन', 'Silence', ['मौ', 'न'], 0),
  ],
  'ri': [
    MatraWord('मृग', 'Deer', ['मृ', 'ग'], 0), MatraWord('गृह', 'Home', ['गृ', 'ह'], 0),
    MatraWord('तृण', 'Blade of grass', ['तृ', 'ण'], 0), MatraWord('घृत', 'Ghee', ['घृ', 'त'], 0),
  ],
  'an': [
    MatraWord('हंस', 'Swan', ['हं', 'स'], 0), MatraWord('रंग', 'Colour', ['रं', 'ग'], 0),
    MatraWord('पंख', 'Wing', ['पं', 'ख'], 0), MatraWord('शंख', 'Conch', ['शं', 'ख'], 0),
    MatraWord('बंद', 'Closed', ['बं', 'द'], 0),
  ],
  'ah': [
    MatraWord('नमः', 'Salute', ['न', 'मः'], 1), MatraWord('अतः', 'So', ['अ', 'तः'], 1),
  ],
};

/// Two words where changing one matra changes the meaning (कम → काम).
/// [from] is the starting word; the child writes the matra of [to.unit].
class MatraPair {
  final MatraWord from, to;
  const MatraPair(this.from, this.to);
}

const matraPairs = [
  MatraPair(MatraWord('कम', 'Less', ['क', 'म'], 0), MatraWord('काम', 'Work', ['का', 'म'], 0)),
  MatraPair(MatraWord('बल', 'Strength', ['ब', 'ल'], 0), MatraWord('बाल', 'Hair', ['बा', 'ल'], 0)),
  MatraPair(MatraWord('दिल', 'Heart', ['दि', 'ल'], 0), MatraWord('दाल', 'Lentils', ['दा', 'ल'], 0)),
  MatraPair(MatraWord('चोर', 'Thief', ['चो', 'र'], 0), MatraWord('चार', 'Four', ['चा', 'र'], 0)),
  MatraPair(MatraWord('पल', 'Moment', ['प', 'ल'], 0), MatraWord('पुल', 'Bridge', ['पु', 'ल'], 0)),
  MatraPair(MatraWord('नाम', 'Name', ['ना', 'म'], 0), MatraWord('नीम', 'Neem tree', ['नी', 'म'], 0)),
  MatraPair(MatraWord('कल', 'Tomorrow', ['क', 'ल'], 0), MatraWord('कील', 'Nail', ['की', 'ल'], 0)),
  MatraPair(MatraWord('शेर', 'Lion', ['शे', 'र'], 0), MatraWord('शोर', 'Noise', ['शो', 'र'], 0)),
  MatraPair(MatraWord('बेल', 'Vine', ['बे', 'ल'], 0), MatraWord('बैल', 'Ox', ['बै', 'ल'], 0)),
  MatraPair(MatraWord('फल', 'Fruit', ['फ', 'ल'], 0), MatraWord('फूल', 'Flower', ['फू', 'ल'], 0)),
];

/// A word with one wrong matra for "Fix the sign": [wrong] has the same
/// blocks as [right] except at [MatraWord.slot].
class MatraFix {
  final List<String> wrong;
  final MatraWord right;
  const MatraFix(this.wrong, this.right);
}

const matraFixes = [
  MatraFix(['दी', 'न'], MatraWord('दिन', 'Day', ['दि', 'न'], 0)),
  MatraFix(['फु', 'ल'], MatraWord('फूल', 'Flower', ['फू', 'ल'], 0)),
  MatraFix(['सा', 'ब'], MatraWord('सेब', 'Apple', ['से', 'ब'], 0)),
  MatraFix(['बे', 'ल'], MatraWord('बैल', 'Ox', ['बै', 'ल'], 0)),
  MatraFix(['मा', 'र'], MatraWord('मोर', 'Peacock', ['मो', 'र'], 0)),
  MatraFix(['दु', 'ध'], MatraWord('दूध', 'Milk', ['दू', 'ध'], 0)),
  MatraFix(['मा', 'स', 'म'], MatraWord('मौसम', 'Weather', ['मौ', 'स', 'म'], 0)),
  MatraFix(['न', 'दि'], MatraWord('नदी', 'River', ['न', 'दी'], 1)),
];

/// Words from the child's own world for the last level, one matra each.
const matraThemes = <(String, String, List<MatraWord>)>[
  ('family', '👨‍👩‍👧', [
    MatraWord('भाई', 'Brother', ['भा', 'ई'], 0), MatraWord('बुआ', 'Aunt (dad’s sister)', ['बु', 'आ'], 0),
    MatraWord('बहू', 'Daughter-in-law', ['ब', 'हू'], 1), MatraWord('ताऊ', 'Uncle (dad’s elder brother)', ['ता', 'ऊ'], 0),
    MatraWord('सास', 'Mother-in-law', ['सा', 'स'], 0),
  ]),
  ('festival', '🪔', [
    MatraWord('तीज', 'Teej festival', ['ती', 'ज'], 0), MatraWord('लौ', 'Flame', ['लौ'], 0),
    MatraWord('रौनक', 'Festive bustle', ['रौ', 'न', 'क'], 0),
  ]),
  ('food', '🍛', [
    MatraWord('चाय', 'Tea', ['चा', 'य'], 0), MatraWord('चावल', 'Rice', ['चा', 'व', 'ल'], 0),
    MatraWord('दही', 'Curd', ['द', 'ही'], 1), MatraWord('केक', 'Cake', ['के', 'क'], 0),
  ]),
];

const _signs = {'ा', 'ि', 'ी', 'ु', 'ू', 'ृ', 'े', 'ै', 'ो', 'ौ', 'ं', 'ँ', 'ः'};

/// The matra written in [unit] (the last vowel sign), or '' for none.
String matraOf(String unit) {
  for (int i = unit.length - 1; i > 0; i--) {
    if (_signs.contains(unit[i])) return unit[i];
  }
  return '';
}

/// Splits Devanagari text into written blocks: a letter with its nukta,
/// joined letters (्) and signs counts as one block (कि, क्ष्मी, ड़ी).
List<String> aksharas(String text) {
  final out = <String>[];
  for (final ch in text.split('')) {
    final c = ch.codeUnitAt(0);
    final joins = c == 0x094D || c == 0x093C || _signs.contains(ch) || (c >= 0x0962 && c <= 0x0963);
    final afterHalant = out.isNotEmpty && out.last.endsWith('्');
    if (out.isNotEmpty && (joins || afterHalant) && c >= 0x0900 && c <= 0x097F) {
      out[out.length - 1] += ch;
    } else if (ch.trim().isNotEmpty) {
      out.add(ch);
    }
  }
  return out;
}
