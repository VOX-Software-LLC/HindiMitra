import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import 'practice_screen.dart';
import 'test_screen.dart';
import '../l10n.dart';

/// Play tab: free practice and scored quizzes behind one toggle (like Learn's
/// Write / Read), so there is one place to go for "something fun".
class PlayScreen extends StatelessWidget {
  const PlayScreen({super.key});

  /// 0 = Practice, 1 = Quiz. Set before switching to the tab to open one.
  static final segment = ValueNotifier<int>(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<int>(
          valueListenable: segment,
          builder: (_, seg, __) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, 0),
              child: Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 3)),
                  child: Row(children: [
                    _seg(0, seg, '🏋️', t('appShell.practice'), const Color(0xFF13A89E)),
                    _seg(1, seg, '🧠', t('appShell.test'), const Color(0xFF6E4EDF)),
                  ]),
                ),
              )),
            ),
            // The two lists carry their own top padding for the status bar; it is already covered here.
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true,
                child: IndexedStack(index: seg, children: const [PracticeScreen(), TestScreen()]))),
          ]),
        ),
      ),
    );
  }

  Widget _seg(int i, int seg, String emoji, String label, Color c) {
    final on = i == seg;
    return Expanded(child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => segment.value = i,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(gradient: on ? toneGradient(c) : null, borderRadius: BorderRadius.circular(9999),
              boxShadow: on ? toyShadow(shade(c), 3) : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(label, style: Fonts.body(15, w: on ? FontWeight.w800 : FontWeight.w700,
                color: on ? Colors.white : AppColors.textSecondary)),
          ]),
        ),
      ),
    ));
  }
}
