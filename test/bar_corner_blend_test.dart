import 'dart:ui' as ui;

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/progress_screen.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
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

  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(null);
}

Future<List<List<int>>> _samplePixels(
  WidgetTester tester,
  GlobalKey pageKey,
  List<Offset> points,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(pageKey),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final bytes =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      return [
        for (final point in points)
          [
            for (var channel = 0; channel < 3; channel++)
              bytes.getUint8(
                (point.dy.toInt() * image.width + point.dx.toInt()) * 4 +
                    channel,
              ),
          ],
      ];
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _SignedOutAuth();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final family in LinguliaThemeFamily.values) {
    for (final brightness in Brightness.values) {
      testWidgets('${family.name} ${brightness.name} bar cutouts show the page',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        // The Flutter test font is wider than the actual UI font.
        tester.view.physicalSize = const Size(640, 874);
        tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetPadding);

        final theme = LinguliaThemes.themeFor(
          family: family,
          brightness: brightness,
        );
        final pageKey = GlobalKey();
        Future<void> pumpPage(Widget page) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: RepaintBoundary(key: pageKey, child: page),
            ),
          );
          await tester.pumpAndSettle();
        }

        // The nav painter includes a soft shadow. Compare the real shell with
        // that same painter on the page backdrop, so the shadow is preserved.
        await pumpPage(GradientShell(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            bottomNavigationBar: WaveBottomNav(
              selectedIndex: 2,
              onDestinationSelected: (_) {},
            ),
          ),
        ));
        final nav = tester.getRect(find.byType(WaveBottomNav));
        final navCutouts = [
          nav.topLeft + const Offset(1, 2),
          nav.topRight + const Offset(-2, 2),
          Offset(nav.left + nav.width * 5 / 6, nav.top + 2),
          nav.topLeft + const Offset(1, 45),
        ];
        final expectedNav = await _samplePixels(tester, pageKey, navCutouts);
        for (final cutout in expectedNav.take(3)) {
          expect(cutout, isNot(expectedNav.last));
        }

        await pumpPage(const MainShell(initialIndex: 2));
        expect(find.text('Jump into any Lingulia feature'), findsOneWidget);
        expect(tester.getRect(find.byType(WaveBottomNav)), nav);
        expect(await _samplePixels(tester, pageKey, navCutouts), expectedNav);

        Future<void> expectAppBarCorners() async {
          final bar = tester.getRect(find.byType(AppBar));
          final points = [
            bar.bottomLeft + const Offset(1, -2),
            bar.bottomLeft + const Offset(1, 1),
            bar.bottomRight + const Offset(-2, -2),
            bar.bottomRight + const Offset(-2, 1),
            Offset(bar.center.dx, bar.bottom - 2),
          ];
          final pixels = await _samplePixels(tester, pageKey, points);
          for (final corner in [0, 2]) {
            for (var channel = 0; channel < 3; channel++) {
              expect(pixels[corner][channel],
                  closeTo(pixels[corner + 1][channel], 2));
            }
            expect(pixels[corner], isNot(pixels.last));
          }
        }

        await expectAppBarCorners(); // Menu in the mobile shell.

        // Follow a real Menu link and return using the app bar.
        final progress = find.text('Progress');
        await tester.ensureVisible(progress);
        await tester.tap(progress);
        await tester.pumpAndSettle();
        expect(find.byType(ProgressScreen), findsOneWidget);
        expect(await _samplePixels(tester, pageKey, navCutouts), expectedNav);
        await expectAppBarCorners();
        await tester.tap(find.byKey(const Key('learn_home_button')));
        await tester.pumpAndSettle();
        expect(find.text('Memorising Made Simple'), findsOneWidget);

        // A standalone route should paint its own backdrop all the way up.
        await pumpPage(const ProgressScreen());
        await expectAppBarCorners();
      });
    }
  }
}
