import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/screens/writing/rough_pad_screen.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';
import 'package:hindi_mitra/widgets/stroke_guide.dart';

/// The rough page on the narrowest phone: no overflow, ink with undo / redo,
/// zoom, lasso delete, and the guide moving away once written over.
void main() {
  late AppStore store;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppData.load();
    store = await AppStore.load();
    await Fonts.preload();
  });

  Future<void> open(WidgetTester tester, List<String> overflows) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      final msg = d.exceptionAsString();
      if (msg.contains('overflowed')) { overflows.add(msg.split('\n').first); } else { prev?.call(d); }
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: RoughPadScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));
  }

  final pad = find.byKey(const ValueKey('rough-pad-surface'));

  Future<void> stroke(WidgetTester tester, List<Offset> pts) async {
    final g = await tester.startGesture(pts.first);
    for (final p in pts.skip(1)) { await g.moveTo(p); }
    await g.up();
    await tester.pump();
  }

  bool enabled(WidgetTester tester, String tip) =>
      tester.widget<InkWell>(find.descendant(of: find.byTooltip(tip), matching: find.byType(InkWell))).onTap != null;

  testWidgets('draw, undo, redo and zoom', (tester) async {
    final overflows = <String>[];
    await open(tester, overflows);
    expect(overflows, isEmpty);
    expect(enabled(tester, 'Undo'), isFalse);

    final r = tester.getRect(pad);
    await stroke(tester, [r.center, r.center + const Offset(40, 10), r.center + const Offset(60, 40)]);
    expect(enabled(tester, 'Undo'), isTrue);
    expect(enabled(tester, 'Clear page'), isTrue);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(enabled(tester, 'Redo'), isTrue);
    expect(enabled(tester, 'Clear page'), isFalse);

    expect(find.text('100%'), findsOneWidget);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    expect(find.text('125%'), findsOneWidget);
    await tester.tap(find.text('125%'));
    await tester.pump();
    expect(find.text('100%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('lasso select then delete', (tester) async {
    await open(tester, []);
    final c = tester.getRect(pad).center + const Offset(0, 60);
    await stroke(tester, [c, c + const Offset(30, 0), c + const Offset(30, 20)]);
    await tester.tap(find.byTooltip('Select'));
    await tester.pump();
    await stroke(tester, [
      c + const Offset(-20, -20), c + const Offset(60, -20), c + const Offset(60, 40), c + const Offset(-20, 40),
    ]);
    expect(find.byTooltip('Duplicate'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pump();
    expect(find.byTooltip('Duplicate'), findsNothing);
    expect(enabled(tester, 'Clear page'), isFalse);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the guide moves to a free spot after writing over it', (tester) async {
    await open(tester, []);
    final g = tester.getRect(find.byType(StrokeOrderGuide).first);
    // Write across the guide, then pause.
    await stroke(tester, [g.centerLeft + const Offset(4, 0), g.center, g.centerRight + const Offset(-4, 0)]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getRect(find.byType(StrokeOrderGuide).first).topLeft, g.topLeft, reason: 'never jumps mid-word');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final moved = tester.getRect(find.byType(StrokeOrderGuide).first);
    expect(moved.topLeft, isNot(g.topLeft));
    expect(moved.overlaps(g.deflate(6)), isFalse, reason: 'new spot is clear of the ink');
  });
}
