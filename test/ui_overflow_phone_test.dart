import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/games_hub/hangman/hangman_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// iPhone 17 Pro logical size used by the overflow sweep.
const Size _phoneSize = Size(402, 874);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  List<String> captureOverflows() {
    final overflows = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = '${details.exceptionAsString()}\n${details.toString()}';
      if (text.contains('A RenderFlex overflowed') ||
          text.contains('overflowed by')) {
        overflows.add(text);
      }
      previous?.call(details);
    };
    addTearDown(() {
      FlutterError.onError = previous;
    });
    return overflows;
  }

  Future<void> pumpAtPhoneWidth(
    WidgetTester tester,
    Widget home,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = _phoneSize;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicDark,
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Phone-width overflow (402×874)', () {
    testWidgets('Hangman keyboard + powers do not RenderFlex overflow',
        (tester) async {
      final overflows = captureOverflows();
      final state = HangmanSessionState(
        sessionId: 'overflow',
        vocabularyId: 'perro',
        secretWord: 'PERRO',
        languageCode: 'General',
        hint: 'dog',
        contextBlurb:
            'Language: General\nList: phrases\nGloss direction: English ≈ “dog”',
        maxWrong: 8,
        difficulty: GameDifficulty.beginner,
      );

      await pumpAtPhoneWidth(
        tester,
        HangmanScreen(
          initialState: state,
          random: Random(7),
          onExit: () {},
        ),
      );

      expect(find.byKey(const Key('hangman_key_Q')), findsOneWidget);
      expect(find.byKey(const Key('hangman_key_P')), findsOneWidget);

      await tester.tap(find.byKey(const Key('hangman_key_R')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hangman_power_reveal_letter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hangman_power_word_context')));
      await tester.pumpAndSettle();

      expect(overflows, isEmpty, reason: overflows.join('\n---\n'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Welcome does not RenderFlex overflow', (tester) async {
      final overflows = captureOverflows();
      await pumpAtPhoneWidth(
        tester,
        const WelcomeScreen(firebaseInitialized: false),
      );
      expect(find.text('Lingulia'), findsOneWidget);
      expect(overflows, isEmpty, reason: overflows.join('\n---\n'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings does not RenderFlex overflow', (tester) async {
      final overflows = captureOverflows();
      await pumpAtPhoneWidth(tester, const AppSettings());
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Billing & AI credits'), findsWidgets);
      // Scroll a bit so long Settings content also lays out.
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(overflows, isEmpty, reason: overflows.join('\n---\n'));
      expect(tester.takeException(), isNull);
    });
  });
}
