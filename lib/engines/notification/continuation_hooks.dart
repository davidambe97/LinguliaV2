/// Late-bound hooks so game / retention / AI engines can request continuation
/// reminders without importing [DefaultNotificationEngine] (avoids cycles).
typedef ContinuationScheduler = Future<void> Function({
  required String kind,
  String? sessionId,
  String title,
  String body,
});

ContinuationScheduler? scheduleContinuationHook;
Future<void> Function(String kind)? cancelContinuationHook;

Future<void> notifyUnfinishedSessionSaved({
  required String kind,
  String? sessionId,
  String title = 'Continue where you left off',
  String body = 'Your session is waiting.',
}) async {
  try {
    final hook = scheduleContinuationHook;
    if (hook == null) return;
    await hook(
      kind: kind,
      sessionId: sessionId,
      title: title,
      body: body,
    );
  } catch (_) {}
}

Future<void> notifyUnfinishedSessionCleared(String kind) async {
  try {
    await cancelContinuationHook?.call(kind);
  } catch (_) {}
}

/// Wire hooks once during notification engine init.
void bindContinuationHooks({
  required ContinuationScheduler schedule,
  required Future<void> Function(String kind) cancel,
}) {
  scheduleContinuationHook = schedule;
  cancelContinuationHook = cancel;
}
