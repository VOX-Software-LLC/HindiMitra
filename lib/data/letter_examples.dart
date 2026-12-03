import 'package:flutter/material.dart';

/// A picture and a scene colour for each letter's example word (letters.json
/// `exampleWord`), so the example reads like a picture card: 🥭 on a mango
/// orange, 🐘 on a jungle green, 🚢 on a sea blue.
class LetterExample {
  final String emoji;
  final Color color;
  const LetterExample(this.emoji, this.color);
}

const _fruit = Color(0xFFF08A3C), _red = Color(0xFFE5484D), _green = Color(0xFF3FA66B),
    _jungle = Color(0xFF2F8F5B), _sea = Color(0xFF2E86C1), _sky = Color(0xFF4AA3DF),
    _purple = Color(0xFF7E57C2), _brown = Color(0xFFA0703C), _gold = Color(0xFFE0A526),
    _pink = Color(0xFFE2649B), _grey = Color(0xFF6B7A90), _fire = Color(0xFFE8642C);

const Map<String, LetterExample> letterExamples = {
  'v01': LetterExample('🍎', _red),     // अनार pomegranate
  'v02': LetterExample('🥭', _fruit),   // आम mango
  'v03': LetterExample('🫛', _brown),   // इमली tamarind
  'v04': LetterExample('🎋', _green),   // ईख sugarcane
  'v05': LetterExample('🦉', _purple),  // उल्लू owl
  'v06': LetterExample('🧶', _pink),    // ऊन wool
  'v07': LetterExample('🧘', _gold),    // ऋषि sage
  'v08': LetterExample('🦶', _pink),    // एड़ी heel
  'v09': LetterExample('👓', _sky),     // ऐनक spectacles
  'v10': LetterExample('🥣', _brown),   // ओखली mortar
  'v11': LetterExample('👩', _pink),    // औरत woman
  'v12': LetterExample('🍇', _purple),  // अंगूर grapes
  'v13': LetterExample('😢', _grey),    // दुःख sorrow
  'c01': LetterExample('🕊️', _pink),    // कबूतर pigeon
  'c02': LetterExample('🐇', _green),   // खरगोश rabbit
  'c03': LetterExample('🪴', _green),   // गमला flower pot
  'c04': LetterExample('🏠', _fruit),   // घर house
  'c05': LetterExample('💪', _gold),    // अंग body part
  'c06': LetterExample('🥄', _grey),    // चम्मच spoon
  'c07': LetterExample('☂️', _sky),     // छाता umbrella
  'c08': LetterExample('🚢', _sea),     // जहाज ship
  'c09': LetterExample('🚩', _fire),    // झंडा flag
  'c10': LetterExample('📚', _purple),  // ज्ञान knowledge
  'c11': LetterExample('🍅', _red),     // टमाटर tomato
  'c12': LetterExample('🛒', _brown),   // ठेला cart
  'c13': LetterExample('🪘', _gold),    // डमरू drum
  'c14': LetterExample('🥁', _fire),    // ढोल drum
  'c15': LetterExample('🏹', _brown),   // बाण arrow
  'c16': LetterExample('🍉', _green),   // तरबूज watermelon
  'c17': LetterExample('🍽️', _gold),    // थाली plate
  'c18': LetterExample('🖋️', _sea),     // दवात inkpot
  'c19': LetterExample('🏹', _jungle),  // धनुष bow
  'c20': LetterExample('🚰', _sky),     // नल tap
  'c21': LetterExample('🪁', _sky),     // पतंग kite
  'c22': LetterExample('🍏', _green),   // फल fruit
  'c23': LetterExample('🐐', _jungle),  // बकरी goat
  'c24': LetterExample('🐻', _brown),   // भालू bear
  'c25': LetterExample('🐟', _sea),     // मछली fish
  'c26': LetterExample('🔥', _fire),    // यज्ञ sacred fire
  'c27': LetterExample('🛞', _gold),    // रथ chariot
  'c28': LetterExample('🍬', _fruit),   // लड्डू sweet ball
  'c29': LetterExample('🌳', _jungle),  // वन forest
  'c30': LetterExample('🦁', _gold),    // शेर lion
  'c31': LetterExample('⬢', _purple),  // षटकोण hexagon
  'c32': LetterExample('🐍', _jungle),  // सपेरा snake charmer
  'c33': LetterExample('🐘', _grey),    // हाथी elephant
  'c34': LetterExample('🛡️', _fire),    // क्षत्रिय warrior
  'c35': LetterExample('🔱', _purple),  // त्रिशूल trident
  'c36': LetterExample('🧙', _purple),  // ज्ञानी wise person
};

LetterExample exampleFor(String letterId) => letterExamples[letterId] ?? const LetterExample('✨', _gold);
