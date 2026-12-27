import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/menu_hub_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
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

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    required ThemeData theme,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(theme: theme, home: home));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  BoxDecoration surfaceDecoration(WidgetTester tester, Finder of) {
    final container = tester.widget<Container>(
      find.descendant(of: of, matching: find.byType(Container)).first,
    );
    return container.decoration! as BoxDecoration;
  }

  testWidgets('dark mode outlines Word of the Day, shortcuts, and search',
      (tester) async {
    await pump(tester, const MainShell(), theme: LinguliaThemes.cosmicDark);

    expect(find.text('Tap for translation'), findsOneWidget);
    final wotd = surfaceDecoration(
      tester,
      find.byKey(const Key('word_of_the_day_card')),
    );
    expect(wotd.border?.top.color, Colors.white);
    expect(wotd.border?.top.width, 2);

    final games = tester.widget<LinguliaSurface>(
      find.descendant(
        of: find.byKey(const Key('shortcut_games')),
        matching: find.byType(LinguliaSurface),
      ),
    );
    expect(games.darkOutline, isTrue);

    final search = tester.widget<Container>(
      find
          .ancestor(
            of: find.byKey(const Key('home_dictionary_search')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
        (search.decoration! as BoxDecoration).border?.top.color, Colors.white);

    final navPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(WaveBottomNav),
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is WaveNavPainter,
        ),
      ),
    );
    expect((navPaint.painter! as WaveNavPainter).outlineColor, Colors.white);
  });

  testWidgets('light mode does not add the dark card outlines', (tester) async {
    await pump(tester, const MainShell(), theme: LinguliaThemes.cosmicLight);

    expect(find.text('Tap for translation'), findsNothing);
    final wotd = surfaceDecoration(
      tester,
      find.byKey(const Key('word_of_the_day_card')),
    );
    expect(wotd.border, isNull);

    final games = tester.widget<LinguliaSurface>(
      find.descendant(
        of: find.byKey(const Key('shortcut_games')),
        matching: find.byType(LinguliaSurface),
      ),
    );
    expect(games.darkOutline, isTrue);
    final gamesDecoration = surfaceDecoration(
      tester,
      find.byKey(const Key('shortcut_games')),
    );
    expect(gamesDecoration.border, isNull);

    final navPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(WaveBottomNav),
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is WaveNavPainter,
        ),
      ),
    );
    expect((navPaint.painter! as WaveNavPainter).outlineColor, isNull);
  });

  testWidgets('dark mode outlines Menu, Settings, and Translate cards',
      (tester) async {
    await pump(
      tester,
      const MainShell(initialIndex: 2),
      theme: LinguliaThemes.cosmicDark,
    );
    final menuCard = tester.widget<LinguliaSurface>(
      find.byType(LinguliaSurface).first,
    );
    expect(menuCard.darkOutline, isTrue);
    expect(
      surfaceDecoration(tester, find.byType(LinguliaSurface).first)
          .border
          ?.top
          .color,
      Colors.white,
    );

    await pump(tester, const AppSettings(), theme: LinguliaThemes.cosmicDark);
    final settingsCard = tester.widget<DecoratedBox>(
      find.byType(DecoratedBox).first,
    );
    expect(
      (settingsCard.decoration as BoxDecoration).border?.top.color,
      Colors.white,
    );

    await pump(
      tester,
      const PhraseManagementScreen(),
      theme: LinguliaThemes.cosmicDark,
    );
    final inputCard = tester.widget<LinguliaSurface>(
      find.ancestor(
        of: find.byKey(const Key('add_phrase_input')),
        matching: find.byType(LinguliaSurface),
      ),
    );
    expect(inputCard.darkOutline, isTrue);
    expect(
      surfaceDecoration(
        tester,
        find.ancestor(
          of: find.byKey(const Key('add_phrase_input')),
          matching: find.byType(LinguliaSurface),
        ),
      ).border?.top.color,
      Colors.white,
    );
  });

  testWidgets('light mode leaves Menu and Translate cards unoutlined',
      (tester) async {
    await pump(
      tester,
      const MenuHubScreen(),
      theme: LinguliaThemes.cosmicLight,
    );
    expect(
      surfaceDecoration(tester, find.byType(LinguliaSurface).first).border,
      isNull,
    );

    await pump(
      tester,
      const PhraseManagementScreen(),
      theme: LinguliaThemes.cosmicLight,
    );
    expect(
      surfaceDecoration(
        tester,
        find.ancestor(
          of: find.byKey(const Key('add_phrase_input')),
          matching: find.byType(LinguliaSurface),
        ),
      ).border,
      isNull,
    );
  });
}
