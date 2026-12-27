import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/ads/lingulia_banner_ad.dart';
import 'package:LingoMate/features/games_hub/games_hub_home.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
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
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Home search field has a white outline', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: const MainShell(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final field = tester.widget<TextField>(
      find.byKey(const Key('home_dictionary_search')),
    );
    expect(field.decoration?.hintStyle?.color, Colors.white);
    final outline = tester.widget<Container>(
      find.ancestor(
        of: find.byKey(const Key('home_dictionary_search')),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = outline.decoration as BoxDecoration;
    expect(decoration.border?.top.color, Colors.white);
    expect(decoration.border?.top.width, 2);
    expect(find.byType(LinguliaBannerAd), findsNothing);
  });

  testWidgets('Translate and Games Hub each host one banner slot',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: const PhraseManagementScreen(embeddedInShell: true),
      ),
    );
    await tester.pump();
    expect(find.byType(LinguliaBannerAd), findsOneWidget);
    expect(find.text('Quick Languages'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: const GamesHubHome(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(GamesHubHome), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(LinguliaBannerAd),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(LinguliaBannerAd), findsOneWidget);
    expect(find.text('Games Hub'), findsWidgets);
  });
}
