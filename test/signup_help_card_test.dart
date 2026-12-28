// ignore_for_file: depend_on_referenced_packages

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/core/auth/auth_gate.dart';
import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/auth/login_screen.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/theme/app_theme.dart';

const _email = 'test@example.com';
const _password = 'test-password';
const _uid = 'new-user';
const _seenKey = 'signupHelpSeen.$_uid';
const _cardKey = Key('lingulia_help_card');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final firebaseAuth = _Auth();
  final card = find.byKey(_cardKey);

  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = firebaseAuth;
  });

  setUp(() {
    firebaseAuth.reset();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> startApp(WidgetTester tester, {bool atLogin = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 874);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    // The signed-in Menu tab uses the real shell but doesn't load cloud data.
    const shell = AuthGate(child: MainShell(initialIndex: 2));
    await tester.pumpWidget(MaterialApp(
      theme: LinguliaThemes.cosmicLight,
      home: atLogin ? LoginScreen() : shell,
      routes: {HomeScreen.id: (_) => shell},
    ));
  }

  testWidgets('a successful signup opens the flipping guide once',
      (tester) async {
    await authService.registerWithEmail(email: _email, password: _password);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(_seenKey), isFalse);

    await startApp(tester);
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    expect(find.byKey(const Key('lingulia_help_flip')), findsOneWidget);
    // It is persisted while the guide is open, not only after closing it.
    await prefs.reload();
    expect(prefs.getBool(_seenKey), isTrue);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(card, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await startApp(tester);
    await tester.pumpAndSettle();
    expect(card, findsNothing);

    await tester.tap(find.text('Lingulia'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('an existing account can log in without opening the guide',
      (tester) async {
    firebaseAuth.accounts[_email] = _uid;
    await startApp(tester, atLogin: true);
    await tester.pump(); // The Login artwork keeps animating while on-screen.
    await tester.enterText(find.byType(TextFormField).at(0), _email);
    await tester.enterText(find.byType(TextFormField).at(1), _password);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Jump into any Lingulia feature'), findsOneWidget);
    expect(card, findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(_seenKey), isFalse);

    await tester.tap(find.text('Lingulia'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
  });

  testWidgets('pending signup help is not shown to a different account',
      (tester) async {
    await authService.registerWithEmail(email: _email, password: _password);
    const differentEmail = 'returning@example.com';
    firebaseAuth.accounts[differentEmail] = 'returning-user';
    await authService.signInWithEmail(
      email: differentEmail,
      password: _password,
    );
    await startApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Jump into any Lingulia feature'), findsOneWidget);
    expect(card, findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(_seenKey), isFalse);
    expect(prefs.containsKey('signupHelpSeen.returning-user'), isFalse);
  });
}

class _Auth extends FirebaseAuthPlatform {
  final accounts = <String, String>{};
  UserPlatform? _currentUser;

  void reset() {
    accounts.clear();
    _currentUser = null;
  }

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) =>
      this;

  @override
  UserPlatform? get currentUser => _currentUser;

  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(_currentUser);

  @override
  Future<UserCredentialPlatform> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    accounts[email] = _uid;
    return _signIn(email, isNewUser: true);
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailAndPassword(
    String email,
    String password,
  ) async =>
      _signIn(email, isNewUser: false);

  UserCredentialPlatform _signIn(String email, {required bool isNewUser}) {
    final user = _User(this, accounts[email]!, email);
    _currentUser = user;
    return _Credential(
      auth: this,
      user: user,
      additionalUserInfo: AdditionalUserInfo(isNewUser: isNewUser),
    );
  }
}

class _Credential extends UserCredentialPlatform {
  _Credential({required super.auth, super.user, super.additionalUserInfo});
}

class _User extends UserPlatform {
  _User(FirebaseAuthPlatform auth, String uid, String email)
      : super(
          auth,
          _MultiFactor(auth),
          PigeonUserDetails(
            userInfo: PigeonUserInfo(
              uid: uid,
              email: email,
              isAnonymous: false,
              isEmailVerified: false,
            ),
            providerData: [],
          ),
        );
}

class _MultiFactor extends MultiFactorPlatform {
  _MultiFactor(super.auth);
}
