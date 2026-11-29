import 'package:flutter/material.dart';
import '../data/letter_examples.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';

/// A letter's example word as a picture card: the word's icon in a tile, the
/// Hindi word and its meaning, all on a background in the word's own scene
/// colour with a large faded copy of the icon behind it.
class ExampleWordCard extends StatelessWidget {
  final HindiLetter letter;
  final String? label;
  final VoidCallback? onListen;
  final bool compact;
  const ExampleWordCard({super.key, required this.letter, this.label, this.onListen, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final ex = exampleFor(letter.id);
    final c = ex.color;
    final tile = compact ? 52.0 : 64.0;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rad.xl),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [c.withOpacity(0.24), c.withOpacity(0.08)]),
        border: Border.all(color: c.withOpacity(0.40), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(right: -10, bottom: -18, child: Opacity(opacity: 0.16,
            child: Text(ex.emoji, style: TextStyle(fontSize: compact ? 76 : 96)))),
        Padding(
          padding: EdgeInsets.all(compact ? Sp.sm + 2 : Sp.md),
          child: Row(children: [
            Container(
              width: tile, height: tile, alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.withOpacity(0.45), width: 2),
                  boxShadow: [BoxShadow(color: c.withOpacity(0.30), blurRadius: 10, offset: const Offset(0, 4))]),
              child: Text(ex.emoji, style: TextStyle(fontSize: compact ? 28 : 34)),
            ),
            const SizedBox(width: Sp.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (label != null)
                Text(label!.toUpperCase(), style: Fonts.body(11, w: FontWeight.w800, color: c).copyWith(letterSpacing: 0.8)),
              Text(letter.exampleWord, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: Fonts.hindi(compact ? 24 : 30, color: AppColors.textPrimary, height: 1.3)),
              Text(letter.exampleMeaning, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: Fonts.body(compact ? 13 : 15, w: FontWeight.w700, color: AppColors.textSecondary)),
            ])),
            if (onListen != null)
              IconButton(onPressed: onListen, color: c, icon: const Icon(Icons.volume_up_rounded)),
          ]),
        ),
      ]),
    );
  }
}
