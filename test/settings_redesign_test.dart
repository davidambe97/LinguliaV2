import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/settings/account_privacy_screen.dart';
import 'package:LingoMate/features/settings/appearance_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';
import 'package:LingoMate/theme/theme_controller.dart';

import 'signed_out_firebase.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpSignedOutFirebase);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await themeController.load();
  });

  Future<void> pumpSettings(WidgetTester tester, Widget home) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: home,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('Menu opens the redesigned Settings hub', (tester) async {
    await pumpSettings(tester, const MainShell(initialIndex: 2));
    final settings = find.text('Settings');
    await tester.scrollUntilVisible(settings, 180);
    await tester.pumpAndSettle();
    await tester.tap(settings);
    await tester.pumpAndSettle();

    expect(find.byType(AppSettings), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byKey(const Key('settings_billing_hero')), findsOneWidget);
    expect(find.text('Billing & AI credits'), findsOneWidget);
    expect(find.text('Account Management'), findsNothing);
    expect(find.text('Ad privacy choices'), findsNothing);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Main language'), findsOneWidget);
    expect(find.text('Preferred learning language'), findsOneWidget);
    expect(find.text('Pronunciation speed'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Phrase history'), findsOneWidget);
    final account = find.byKey(const Key('settings_account_privacy_row'));
    await tester.scrollUntilVisible(account, 120);
    await tester.pumpAndSettle();
    expect(find.text('Support & account'), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);
    expect(find.text('Account & privacy'), findsOneWidget);

    await tester.tap(account);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPrivacyScreen), findsOneWidget);
    expect(find.text('Ad privacy choices'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('learn_home_button')));
    await tester.pumpAndSettle();
    expect(find.text('Memorising Made Simple'), findsOneWidget);
  });

  testWidgets('Appearance row opens theme and display mode controls',
      (tester) async {
    await pumpSettings(tester, const AppSettings());
    await tester.tap(find.byKey(const Key('settings_appearance_row')));
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsWidgets);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Cosmic'), findsWidgets);
    expect(find.text('Aurora'), findsOneWidget);
    expect(find.text('Display mode'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.byKey(const Key('appearance_theme_aurora')));
    await tester.pumpAndSettle();
    expect(themeController.family, LinguliaThemeFamily.aurora);

    await tester.tap(find.byKey(const Key('appearance_mode_dark')));
    await tester.pumpAndSettle();
    expect(themeController.mode, ThemeMode.dark);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Aurora'), findsOneWidget);
  });

  testWidgets('Account and privacy keeps existing account actions',
      (tester) async {
    await pumpSettings(tester, const AccountPrivacyScreen());

    expect(find.text('Account & privacy'), findsOneWidget);
    expect(find.byKey(const Key('account_profile_header')), findsOneWidget);
    expect(find.text('Account details'), findsOneWidget);
    expect(find.text('Account recovery'), findsOneWidget);
    expect(find.text('Billing & AI credits'), findsOneWidget);
    expect(find.text('Ad privacy choices'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account_details_row')));
    await tester.pumpAndSettle();
    expect(find.text('Account details'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('Pronunciation speed can be changed from Settings',
      (tester) async {
    await pumpSettings(tester, const AppSettings());
    await tester.tap(find.byKey(const Key('settings_pronunciation_row')));
    await tester.pumpAndSettle();
    expect(find.text('Slow'), findsOneWidget);
    await tester.tap(find.text('Slow'));
    await tester.pumpAndSettle();
    expect(find.text('Slow'), findsWidgets);
  });

  testWidgets('Appearance screen title stays centred', (tester) async {
    await pumpSettings(tester, const AppearanceScreen());
    final title = tester.getRect(find.widgetWithText(AppBar, 'Appearance'));
    expect((title.center.dx - 201).abs(), lessThan(12));
  });
}
