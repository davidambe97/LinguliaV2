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
import 'package:LingoMate/features/shell/main_shell.dart';
import 'package:LingoMate/shared/session/session_store.dart';

/// Opens the exact unfinished session (or tab) for a notification payload.
class NotificationRouter {
  NotificationRouter({
    DefaultRetentionEngine? retention,
    HangmanEngine? hangman,
    WordSudokuEngine? sudoku,
    DefaultAiPracticeEngine? practice,
  })  : _retention = retention ?? DefaultRetentionEngine(),
        _hangman = hangman ?? HangmanEngine(),
        _sudoku = sudoku ?? WordSudokuEngine(),
        _practice = practice ?? DefaultAiPracticeEngine();

  final DefaultRetentionEngine _retention;
  final HangmanEngine _hangman;
  final WordSudokuEngine _sudoku;
  final DefaultAiPracticeEngine _practice;

  Future<void> handlePayload(String? payload) async {
    final route = NotificationPayloads.parse(payload);
    if (route == null) {
      debugPrint('NotificationRouter: ignore payload=$payload');
      return;
    }
    await handleRoute(route);
  }

  Future<void> handleRoute(NotificationRoute route) async {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      debugPrint('NotificationRouter: navigator not ready');
      return;
    }

    switch (route.type) {
      case NotificationRouteType.vocab:
      case NotificationRouteType.home:
        await _openShell(nav, tab: 0);
        return;
      case NotificationRouteType.retentionDue:
        await _openShell(nav, tab: 2);
        return;
      case NotificationRouteType.weeklyPuzzle:
      case NotificationRouteType.streak:
        await _openShell(nav, tab: 1);
        return;
      case NotificationRouteType.continueSession:
        await _openContinuation(nav, route);
        return;
    }
  }

  Future<void> _openContinuation(
    NavigatorState nav,
    NotificationRoute route,
  ) async {
    final kind = route.sessionKind ?? '';
    try {
      if (kind == SessionKinds.review) {
        final state = await _retention.loadUnfinishedSession();
        if (state == null || state.questions.isEmpty) {
          await _openShell(nav, tab: 2);
          return;
        }
        await _openShell(nav, tab: 2);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => ReviewSessionScreen(
              initialState: state,
              retentionEngine: _retention,
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.forGame(GameIds.hangman) ||
          kind == GameIds.hangman) {
        final state = await _hangman.resumeSession();
        if (state == null) {
          await _openShell(nav, tab: 1);
          return;
        }
        await _openShell(nav, tab: 1);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => HangmanScreen(
              initialState: state,
              engine: _hangman,
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.forGame(GameIds.wordSudoku) ||
          kind == GameIds.wordSudoku) {
        final state = await _sudoku.resumeSession();
        if (state == null) {
          await _openShell(nav, tab: 1);
          return;
        }
        await _openShell(nav, tab: 1);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => WordSudokuScreen(
              initialState: state,
              engine: _sudoku,
            ),
          ),
        );
        return;
      }

      if (kind == SessionKinds.practice) {
        final state = await _practice.loadUnfinishedSession();
        if (state == null) {
          await _openShell(nav, tab: 2);
          return;
        }
        await _openShell(nav, tab: 2);
        await nav.push(
          MaterialPageRoute(
            builder: (_) => AiPracticeSessionScreen(
              initialState: state,
              practiceEngine: _practice,
            ),
          ),
        );
        return;
      }

      await _openShell(nav, tab: 0);
    } catch (e, st) {
      debugPrint('NotificationRouter continuation failed: $e\n$st');
      await _openShell(nav, tab: 0);
    }
  }

  Future<void> _openShell(NavigatorState nav, {required int tab}) async {
    nav.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => AuthGate(
          child: MainShell(initialIndex: tab),
        ),
        settings: const RouteSettings(name: MainShell.id),
      ),
      (route) => false,
    );
    // Let the shell mount before pushing a session route on top.
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

final notificationRouter = NotificationRouter();
