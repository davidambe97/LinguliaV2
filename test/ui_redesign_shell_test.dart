import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'test',
          appId: '1:test:web:test',
          messagingSenderId: 'test',
          projectId: 'test',
        ),
      );
    } catch (_) {
      // Already initialized by a prior suite in the same process.
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(402, 874),
    ShellFeature? feature,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: MainShell(initialFeature: feature),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Wave bottom nav shows Add Home Menu with Home center',
      (tester) async {
    await pumpShell(tester);

    expect(find.byType(WaveBottomNav), findsOneWidget);
    expect(find.text('Add'), findsWidgets);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Menu'), findsWidgets);
    expect(find.text('Lingulia'), findsOneWidget);
    expect(find.text('Memorising Made Simple'), findsOneWidget);
    expect(find.text('Word of the Day'), findsOneWidget);
    expect(find.text('Daily Review'), findsOneWidget);
    expect(find.byKey(const Key('shortcut_dictionary')), findsOneWidget);
    expect(find.byKey(const Key('shortcut_games')), findsOneWidget);
  });

  testWidgets('Add and Menu tabs switch without Material NavigationBar',
      (tester) async {
    await pumpShell(tester);

    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Add').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Translate and Add Phrase'), findsOneWidget);
    expect(find.text('Quick Languages'), findsOneWidget);
    expect(find.text('Save to Collection'), findsOneWidget);
    expect(find.text('Add to Collection'), findsOneWidget);
    expect(find.byKey(const Key('add_swap_languages')), findsOneWidget);
    expect(find.byKey(const Key('add_to_collection_button')), findsOneWidget);
    // Quick Languages must appear above Save to Collection in the tree.
    final quickY = tester.getTopLeft(find.text('Quick Languages')).dy;
    final saveY = tester.getTopLeft(find.text('Save to Collection')).dy;
    expect(quickY < saveY, isTrue);

    await tester.tap(find.text('Menu').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Jump into any Lingulia feature'), findsOneWidget);

    await tester.tap(find.text('Home').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Memorising Made Simple'), findsOneWidget);
  });

  testWidgets('Games Hub feature keeps wave bottom nav', (tester) async {
    await pumpShell(tester, feature: ShellFeature.gamesHub);

    expect(find.byType(WaveBottomNav), findsOneWidget);
    expect(find.text('Games Hub'), findsOneWidget);
    expect(find.byKey(const Key('learn_home_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('learn_home_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Memorising Made Simple'), findsOneWidget);
  });

  testWidgets('Desktop sidebar exposes same destinations', (tester) async {
    await pumpShell(tester, size: const Size(1100, 800));

    expect(find.byType(WaveBottomNav), findsNothing);
    expect(find.text('Add'), findsWidgets);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Menu'), findsWidgets);
    expect(find.text('Dictionary'), findsWidgets);
    expect(find.text('Games Hub'), findsWidgets);
  });
}
