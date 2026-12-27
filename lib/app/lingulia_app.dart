import 'package:flutter/material.dart';

import 'package:LingoMate/core/auth/auth_gate.dart';
import 'package:LingoMate/features/auth/forgot_password_screen.dart';
import 'package:LingoMate/features/auth/login_screen.dart';
import 'package:LingoMate/features/auth/registration_page.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_history_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/phrase_management/translation_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/settings/notification_settings_screen.dart';
import 'package:LingoMate/engines/ai_practice/mock_practice_provider.dart';
import 'package:LingoMate/engines/ai_practice/practice_models.dart';
import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_state.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_state.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_session_screen.dart';
import 'package:LingoMate/features/games_hub/hangman/hangman_screen.dart';
import 'package:LingoMate/features/games_hub/sudoku/word_sudoku_screen.dart';
import 'package:LingoMate/features/retention/review_results_screen.dart';
import 'package:LingoMate/features/retention/review_session_screen.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/app/app_globals.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';
import 'package:LingoMate/features/billing/monetization_bootstrap.dart';
import 'package:LingoMate/theme/theme_controller.dart';

/// Root MaterialApp wired to Cosmic/Aurora [themeController].
class LinguliaApp extends StatelessWidget {
  const LinguliaApp({
    super.key,
    required this.firebaseInitialized,
    required this.notificationsInitialized,
  });

  final bool firebaseInitialized;
  final bool notificationsInitialized;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        // Web screenshot helpers: /?theme=cosmic&mode=dark&screen=play
        // Preview screens skip AuthGate so CI/media capture works unsigned.
        final preview = themeController.previewScreen;
        Widget home;
        switch (preview) {
          case 'settings':
            home = const AppSettings();
            break;
          case 'play':
            // Keep Games Hub inside shell so Add / Home / Menu stay available.
            home = const MainShell(initialFeature: ShellFeature.gamesHub);
            break;
          case 'hangman':
            home = HangmanScreen(
              initialState: _previewHangmanSession(),
              onExit: () => themeController.setPreviewScreen('play'),
            );
            break;
          case 'hangman-context':
            home = HangmanScreen(
              initialState: _previewHangmanSession(contextRevealed: true),
              onExit: () => themeController.setPreviewScreen('play'),
            );
            break;
          case 'hangman-letter':
            home = HangmanScreen(
              initialState: _previewHangmanSession(letterRevealUsed: true),
              onExit: () => themeController.setPreviewScreen('play'),
            );
            break;
          case 'sudoku':
            home = WordSudokuScreen(
              initialState: _previewSudokuSession(),
              onExit: () => themeController.setPreviewScreen('play'),
            );
            break;
          case 'remember':
            home = const MainShell(initialFeature: ShellFeature.remember);
            break;
          case 'review':
            home = ReviewSessionScreen(
              initialState: _previewReviewSession(),
            );
            break;
          case 'review-results':
            home = ReviewResultsScreen(state: _previewReviewResults());
            break;
          case 'ai-practice':
            home = const AiPracticeHome();
            break;
          case 'ai-session':
            home = AiPracticeSessionScreen(
              initialState: _previewPracticeSession(),
            );
            break;
          case 'notifications':
            home = const NotificationSettingsScreen();
            break;
          case 'shell':
          case 'home':
            home = const MainShell();
            break;
          default:
            home = WelcomeScreen(firebaseInitialized: firebaseInitialized);
        }

        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: themeController.lightTheme,
          darkTheme: themeController.darkTheme,
          themeMode: themeController.mode,
          builder: (context, child) {
            return LinguliaStatusChrome(
              child: GradientShell(
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: MonetizationBootstrap(child: home),
          routes: {
            WelcomeScreen.id: (context) =>
                WelcomeScreen(firebaseInitialized: firebaseInitialized),
            // Legacy Home route opens Learn · Play · Remember shell.
            HomeScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: const MainShell(),
                ),
            MainShell.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: const MainShell(),
                ),
            LoginScreen.id: (context) => firebaseInitialized
                ? LoginScreen()
                : const ServiceUnavailableScreen(
                    title: 'Login unavailable',
                    message: 'No Firebase Web app is configured.\n\n'
                        'Your project (central-octane-440120-e8 / 903750963518) '
                        'currently has iOS + Android apps only. Web login needs a '
                        'Web app (appId like 1:…:web:…).\n\n'
                        'Do this:\n'
                        '1) Firebase Console → Project settings → Your apps\n'
                        '2) Add app → Web (</>)\n'
                        '3) Copy apiKey, appId, messagingSenderId, projectId, '
                        'authDomain, storageBucket\n'
                        '4) Either paste into lib/firebase_options.dart or restart '
                        'preview with FIREBASE_WEB_* dart-defines\n'
                        '(or run: flutterfire configure and select Web)\n\n'
                        'Do not reuse the iOS or Android appId for web.',
                  ),
            NotificationSettingsScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: NotificationSettingsScreen(),
                ),
            RegistrationPage.id: (context) => RegistrationPage(),
            PhraseManagementScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: PhraseManagementScreen(),
                ),
            AppSettings.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: const AppSettings(),
                ),
            TranslationsPage.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: TranslationsPage(),
                ),
            PhraseHistoryScreen.id: (context) => AuthGate(
                  firebaseInitialized: firebaseInitialized,
                  child: PhraseHistoryScreen(),
                ),
            ForgotPasswordScreen.id: (context) => ForgotPasswordScreen(),
          },
        );
      },
    );
  }
}

/// Unsigned web preview helpers for Phase 6–7 screenshots.
///
/// Default mirrors the blind-guess fail case (PERRO / General · Beginner)
/// with the always-on English gloss and unused powers.
HangmanSessionState _previewHangmanSession({
  bool contextRevealed = false,
  bool letterRevealUsed = false,
}) {
  const secret = 'PERRO';
  final guessed = <String>[
    if (letterRevealUsed) 'P',
  ];
  return HangmanSessionState(
    sessionId: 'preview_hangman',
    vocabularyId: 'preview-perro',
    secretWord: secret,
    languageCode: 'General',
    hint: 'dog',
    contextBlurb:
        'Language: General\nList: phrases\nGloss direction: English ≈ “dog”',
    guessedLetters: guessed,
    letterRevealUsed: letterRevealUsed,
    contextRevealed: contextRevealed,
    maxWrong: HangmanDifficultyDefaults.beginner.maxWrong,
    difficulty: GameDifficulty.beginner,
    collectionKey: 'General',
    startedAt: DateTime.now(),
  );
}

WordSudokuSessionState _previewSudokuSession() {
  const symbols = ['casa', 'perro', 'gato', 'sol'];
  const solution = [
    ['casa', 'perro', 'gato', 'sol'],
    ['gato', 'sol', 'casa', 'perro'],
    ['perro', 'casa', 'sol', 'gato'],
    ['sol', 'gato', 'perro', 'casa'],
  ];
  const board = [
    ['casa', '', 'gato', ''],
    ['', 'sol', '', 'perro'],
    ['perro', '', '', 'gato'],
    ['', 'gato', 'perro', ''],
  ];
  const givenMask = [
    [true, false, true, false],
    [false, true, false, true],
    [true, false, false, true],
    [false, true, true, false],
  ];
  return WordSudokuSessionState(
    sessionId: 'preview_sudoku',
    size: 4,
    boxRows: 2,
    boxCols: 2,
    symbols: symbols,
    meanings: const {
      'casa': 'house',
      'perro': 'dog',
      'gato': 'cat',
      'sol': 'sun',
    },
    vocabularyIds: const ['1', '2', '3', '4'],
    board: board.map((r) => List<String>.from(r)).toList(),
    solution: solution.map((r) => List<String>.from(r)).toList(),
    givenMask: givenMask.map((r) => List<bool>.from(r)).toList(),
    difficulty: GameDifficulty.beginner,
    languageCode: 'Spanish',
    startedAt: DateTime.now(),
  );
}

ReviewSessionState _previewReviewSession() {
  const questions = [
    ReviewQuestion(
      vocabularyId: 'preview-1',
      prompt: 'la estación',
      correctAnswer: 'the season',
      languageCode: 'Spanish',
      direction: ReviewDirection.foreignToNative,
      format: ReviewQuestionFormat.multipleChoice,
      options: ['the season', 'the station', 'the reason', 'the event'],
      surfaceForm: 'la estación',
      gloss: 'the season',
    ),
    ReviewQuestion(
      vocabularyId: 'preview-2',
      prompt: 'bonjour',
      correctAnswer: 'hello',
      languageCode: 'French',
      direction: ReviewDirection.foreignToNative,
      format: ReviewQuestionFormat.multipleChoice,
      options: ['hello', 'goodbye', 'please', 'thanks'],
      surfaceForm: 'bonjour',
      gloss: 'hello',
    ),
  ];
  return ReviewSessionState(
    sessionId: 'preview_review',
    questions: questions,
    currentIndex: 0,
    startedAt: DateTime.now(),
  );
}

ReviewSessionState _previewReviewResults() {
  final base = _previewReviewSession();
  return base.copyWith(
    completed: true,
    currentIndex: base.questions.length,
    results: const [
      ReviewAnswerResult(
        vocabularyId: 'preview-1',
        response: 'the season',
        correct: true,
        quality: 4,
      ),
      ReviewAnswerResult(
        vocabularyId: 'preview-2',
        response: 'goodbye',
        correct: false,
        quality: 1,
      ),
    ],
  );
}

PracticeSessionState _previewPracticeSession() {
  final exercise = const MockPracticeProvider().generate(
    vocabulary: const [
      VocabularyItem(
        id: 'preview-casa',
        surfaceForm: 'casa',
        gloss: 'house',
        languageCode: 'Spanish',
      ),
      VocabularyItem(
        id: 'preview-perro',
        surfaceForm: 'perro',
        gloss: 'dog',
        languageCode: 'Spanish',
      ),
    ],
    promptHint: 'home life',
    provider: 'mock_preview',
  );
  return PracticeSessionState(
    exercise: exercise,
    startedAt: DateTime.now(),
  );
}
