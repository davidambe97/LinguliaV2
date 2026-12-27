import 'dart:ui' as ui;

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_session_screen.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/theme/app_theme.dart';

class _SignedOutAuth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) =>
      this;

  @override
  UserPlatform? get currentUser => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _SignedOutAuth();
  });

  final session = PracticeSessionState(
    exercise: const MockPracticeProvider().generate(
      vocabulary: const [
        VocabularyItem(id: '1', surfaceForm: 'casa', gloss: 'house'),
      ],
      promptHint: null,
    ),
  );
  final cases = [
    (
      'embedded practice',
      const MainShell(initialFeature: ShellFeature.aiPractice),
      LinguliaThemes.auroraLight,
    ),
    (
      'standalone practice',
      const AiPracticeHome(),
      LinguliaThemes.cosmicDark,
    ),
    (
      'active question',
      AiPracticeSessionScreen(initialState: session),
      LinguliaThemes.auroraLight,
    ),
    (
      'completed session',
      AiPracticeSessionScreen(initialState: session.copyWith(completed: true)),
      LinguliaThemes.cosmicDark,
    ),
  ];

  for (final (label, screen, theme) in cases) {
    testWidgets('$label shows the page gradient through both AppBar corners',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      // The test font is wider than the real UI font; stay in the mobile shell
      // without letting unrelated text overflow during the pixel comparison.
      tester.view.physicalSize = const Size(640, 874);
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetPadding);

      final pageKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: RepaintBoundary(key: pageKey, child: screen),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.getRect(find.byType(AppBar));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(pageKey),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          List<int> rgb(int x, int y) {
            final offset = (y * image.width + x) * 4;
            return [for (var i = 0; i < 3; i++) bytes.getUint8(offset + i)];
          }

          final cornerY = bar.bottom.toInt() - 2;
          final bodyY = bar.bottom.toInt() + 1;
          final header = rgb(bar.center.dx.toInt(), cornerY);
          for (final x in [bar.left.toInt() + 1, bar.right.toInt() - 2]) {
            final corner = rgb(x, cornerY);
            final page = rgb(x, bodyY);
            for (var channel = 0; channel < 3; channel++) {
              expect(corner[channel], closeTo(page[channel], 2));
            }
            expect(corner, isNot(header));
          }
        } finally {
          image.dispose();
        }
      });
    });
  }
}
