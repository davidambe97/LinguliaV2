import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/lingulia_help_card.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

import 'signed_out_firebase.dart';

const _logo = Key('lingulia_logo');
const _card = Key('lingulia_help_card');
const _flip = Key('lingulia_help_flip');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpSignedOutFirebase);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void setViewport(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  for (final family in LinguliaThemeFamily.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
          'Home logo flips open and dismisses in ${family.name} ${brightness.name}',
          (tester) async {
        setViewport(tester, const Size(402, 874));
        await tester.pumpWidget(MaterialApp(
          theme: LinguliaThemes.themeFor(
            family: family,
            brightness: brightness,
          ),
          home: const MainShell(),
        ));
        await tester.pumpAndSettle();
        final logo = find.byKey(_logo);
        final card = find.byKey(_card);
        final logoRect = tester.getRect(logo);

        expect(card, findsNothing);
        await tester.tap(logo);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final midFlip = tester.widget<Transform>(find.byKey(_flip)).transform;
        expect(midFlip.entry(0, 0), inExclusiveRange(0.0, 1.0));
        expect(midFlip.entry(0, 2), isNot(0.0));
        await tester.pumpAndSettle();
        final faceOn = tester.widget<Transform>(find.byKey(_flip)).transform;
        expect(faceOn.entry(0, 0), 1.0);
        expect(faceOn.entry(0, 2), 0.0);

        expect(
          tester.widget<Dialog>(card).backgroundColor,
          linguliaColorsOf(tester.element(logo)).cardFill,
        );
        for (final tip in [
          'Word of the Day',
          'Quick add',
          'Phrase status',
          'Profile shortcuts',
          'Daily Review',
        ]) {
          expect(find.descendant(of: card, matching: find.text(tip)),
              findsOneWidget);
        }

        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();
        expect(card, findsNothing);
        expect(tester.getRect(logo), logoRect);

        await tester.tap(logo);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(card, findsNothing);
        expect(tester.getRect(logo), logoRect);

        await tester.tap(find.text('Menu').last);
        await tester.pumpAndSettle();
        expect(find.text('Jump into any Lingulia feature'), findsOneWidget);
      });
    }
  }

  testWidgets('wide sidebar logo opens the same help from Menu',
      (tester) async {
    setViewport(tester, const Size(1120, 780));
    await tester.pumpWidget(const MaterialApp(
      home: MainShell(initialIndex: 2),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lingulia'));
    await tester.pumpAndSettle();
    expect(find.byKey(_card), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(_card), findsNothing);
    expect(find.text('Jump into any Lingulia feature'), findsOneWidget);
  });

  testWidgets('help scrolls at large text size and respects reduced motion',
      (tester) async {
    setViewport(tester, const Size(320, 420));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: const Scaffold(
        body: Center(
          child: LinguliaHelpTrigger(child: Icon(Icons.menu_book_rounded)),
        ),
      ),
    ));
    await tester.tap(find.byType(LinguliaHelpTrigger));
    await tester.pump();
    final card = find.byKey(_card);
    expect(card, findsOneWidget);
    expect(find.byKey(_flip), findsNothing);

    final scrollable = find.descendant(
      of: card,
      matching: find.byType(Scrollable),
    );
    final finalTip = find.text('Daily Review');
    expect(finalTip.hitTestable(), findsNothing);
    await tester.ensureVisible(finalTip);
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(scrollable).position.pixels,
        greaterThan(0));
    expect(finalTip.hitTestable(), findsOneWidget);

    final close = find.text('Got it');
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
  });
}
