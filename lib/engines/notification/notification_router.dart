import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/app/app_globals.dart';
import 'package:LingoMate/core/auth/auth_gate.dart';
import 'package:LingoMate/engines/ai_practice/default_ai_practice_engine.dart';
import 'package:LingoMate/engines/game/game_config.dart';
import 'package:LingoMate/engines/game/hangman/hangman_engine.dart';
import 'package:LingoMate/engines/game/sudoku/word_sudoku_engine.dart';
import 'package:LingoMate/engines/notification/notification_payloads.dart';
import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_session_screen.dart';
import 'package:LingoMate/features/games_hub/hangman/hangman_screen.dart';
import 'package:LingoMate/features/games_hub/sudoku/word_sudoku_screen.dart';
import 'package:LingoMate/features/retention/review_session_screen.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Opens the exact unfinished session (or tab) for a notification payload.
class NotificationRouter {
  NotificationRouter({
    DefaultRetentionEngine? retention,
    HangmanEngine? hangman,
    WordSudokuEngine? sudoku,
    DefaultAiPracticeEngine? practice,
    FirebaseAuth? auth,
  })  : _retention = retention ?? DefaultRetentionEngine(),
        _hangman = hangman ?? HangmanEngine(),
        _sudoku = sudoku ?? WordSudokuEngine(),
        _practice = practice ?? DefaultAiPracticeEngine(),
        _auth = auth ?? FirebaseAuth.instance;

  final DefaultRetentionEngine _retention;
  final HangmanEngine _hangman;
  final WordSudokuEngine _sudoku;
  final DefaultAiPracticeEngine _practice;
  final FirebaseAuth _auth;

  Future<void> handlePayload(String? payload, {int attempt = 0}) async {
    final route = NotificationPayloads.parse(payload);
    if (route == null) {
      debugPrint('NotificationRouter: ignore payload=$payload');
      return;
    }
    await handleRoute(route, attempt: attempt);
  }

  Future<void> handleRoute(NotificationRoute route, {int attempt = 0}) async {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      if (attempt >= 20) {
        debugPrint('NotificationRouter: navigator never ready');
        throw StateError('Navigator not ready');
      }
      debugPrint('NotificationRouter: navigator not ready; retry $attempt');
      await Future<void>.delayed(Duration(milliseconds: 200 + attempt * 100));
      return handleRoute(route, attempt: attempt + 1);
    }

    switch (route.type) {
      case NotificationRouteType.vocab:
      case NotificationRouteType.home:
        await _openShell(nav);
        return;
      case NotificationRouteType.retentionDue:
        await _openShell(nav, feature: ShellFeature.remember);
        return;
      case NotificationRouteType.weeklyPuzzle:
      case NotificationRouteType.streak:
        await _openShell(nav, feature: ShellFeature.gamesHub);
        return;
      case NotificationRouteType.continueSession:
        await _openContinuation(nav, route);
        return;
    }
  }

  bool get _signedIn => _auth.currentUser != null;

  bool _sessionIdMatches(String? expected, String? actual) {
    if (expected == null || expected.isEmpty) return true;
    return actual == expected;
  }

  Future<void> _openContinuation(
    NavigatorState nav,
    NotificationRoute route,
  ) async {
    if (!_signedIn) {
      debugPrint('NotificationRouter: continuation requires sign-in');
      await _openShell(nav);
      return;
    }

    final kind = route.sessionKind ?? '';
    final expectedId = route.sessionId;
    try {
      if (kind == SessionKinds.review) {
        final state = await _retention.loadUnfinishedSession();
        if (state == null ||
            state.questions.isEmpty ||
            !_sessionIdMatches(expectedId, state.sessionId)) {
          await _openShell(nav, feature: ShellFeature.remember);
          return;
        }
        await _openShell(nav, feature: ShellFeature.remember);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => AuthGate(
              child: ReviewSessionScreen(
                initialState: state,
                retentionEngine: _retention,
              ),
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.forGame(GameIds.hangman) ||
          kind == GameIds.hangman) {
        final state = await _hangman.resumeSession();
        if (state == null ||
            !_sessionIdMatches(expectedId, state.sessionId)) {
          await _openShell(nav, feature: ShellFeature.gamesHub);
          return;
        }
        await _openShell(nav, feature: ShellFeature.gamesHub);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => AuthGate(
              child: HangmanScreen(
                initialState: state,
                engine: _hangman,
              ),
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.forGame(GameIds.wordSudoku) ||
          kind == GameIds.wordSudoku) {
        final state = await _sudoku.resumeSession();
        if (state == null ||
            !_sessionIdMatches(expectedId, state.sessionId)) {
          await _openShell(nav, feature: ShellFeature.gamesHub);
          return;
        }
        await _openShell(nav, feature: ShellFeature.gamesHub);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => AuthGate(
              child: WordSudokuScreen(
                initialState: state,
                engine: _sudoku,
              ),
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.practice) {
        final state = await _practice.loadUnfinishedSession(
          sessionId: expectedId?.isNotEmpty == true ? expectedId : null,
        );
        if (state == null) {
          await _openShell(nav, feature: ShellFeature.aiPractice);
          return;
        }
        await _openShell(nav, feature: ShellFeature.aiPractice);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => AuthGate(
              child: AiPracticeSessionScreen(
                initialState: state,
                practiceEngine: _practice,
              ),
            ),
          ),
        );
        return;
      }

      await _openShell(nav);
    } catch (e, st) {
      debugPrint('NotificationRouter continuation failed: $e\n$st');
      await _openShell(nav);
    }
  }

  Future<void> _openShell(
    NavigatorState nav, {
    ShellFeature? feature,
  }) async {
    nav.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => AuthGate(
          child: MainShell(
            initialIndex: kLearnHomeTabIndex,
            initialFeature: feature,
          ),
        ),
        settings: const RouteSettings(name: MainShell.id),
      ),
      (route) => false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

final notificationRouter = NotificationRouter();
