import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kind keys for unfinished session restore (filled by later phases).
class SessionKinds {
  const SessionKinds._();

  static const review = 'review';
  static const game = 'game';
  static const practice = 'practice';

  /// Per-game unfinished snapshots (Hangman, Word Sudoku, …).
  static String forGame(String gameId) => 'game_$gameId';
}

/// Serializable snapshot of an unfinished exercise / game / review.
class SessionSnapshot {
  const SessionSnapshot({
    required this.kind,
    this.sessionId,
    this.ownerUid,
    this.payload = const {},
    required this.savedAt,
  });

  final String kind;
  final String? sessionId;

  /// Auth uid that owns this snapshot (rejects cross-account restore).
  final String? ownerUid;
  final Map<String, dynamic> payload;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'kind': kind,
        if (sessionId != null) 'sessionId': sessionId,
        if (ownerUid != null) 'ownerUid': ownerUid,
        'payload': payload,
        'savedAt': savedAt.toIso8601String(),
      };

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    return SessionSnapshot(
      kind: json['kind'] as String? ?? SessionKinds.review,
      sessionId: json['sessionId'] as String?,
      ownerUid: json['ownerUid'] as String?,
      payload: Map<String, dynamic>.from(
        (json['payload'] as Map<String, dynamic>?) ?? const {},
      ),
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Local unfinished-session restore hooks (Phase 5 stub).
///
/// Prefer SharedPreferences (already a dependency). No SQLite / Hive stack.
abstract class SessionStore {
  Future<void> saveUnfinished(SessionSnapshot snapshot);

  Future<SessionSnapshot?> loadUnfinished(String kind);

  Future<void> clearUnfinished(String kind);

  Future<bool> hasUnfinished(String kind);
}

/// SharedPreferences-backed [SessionStore], scoped per authenticated user.
class SharedPreferencesSessionStore implements SessionStore {
  SharedPreferencesSessionStore({
    SharedPreferences? prefs,
    FirebaseAuth? auth,
  })  : _prefs = prefs,
        _auth = auth ?? FirebaseAuth.instance;

  SharedPreferences? _prefs;
  final FirebaseAuth _auth;

  static const _prefix = 'lingulia_unfinished_session_';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String _key(String kind) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return '$_prefix$kind';
    return '$_prefix${uid}_$kind';
  }

  @override
  Future<void> saveUnfinished(SessionSnapshot snapshot) async {
    final prefs = await _ensurePrefs();
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Cannot save unfinished session without a signed-in user');
    }
    final owned = SessionSnapshot(
      kind: snapshot.kind,
      sessionId: snapshot.sessionId,
      ownerUid: uid,
      payload: snapshot.payload,
      savedAt: snapshot.savedAt,
    );
    final ok =
        await prefs.setString(_key(owned.kind), jsonEncode(owned.toJson()));
    if (!ok) {
      throw StateError('Failed to persist unfinished session (${owned.kind})');
    }
  }

  @override
  Future<SessionSnapshot?> loadUnfinished(String kind) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key(kind));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final snap = SessionSnapshot.fromJson(map);
      final uid = _auth.currentUser?.uid;
      if (uid != null &&
          snap.ownerUid != null &&
          snap.ownerUid!.isNotEmpty &&
          snap.ownerUid != uid) {
        await clearUnfinished(kind);
        return null;
      }
      return snap;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearUnfinished(String kind) async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_key(kind));
  }

  @override
  Future<bool> hasUnfinished(String kind) async {
    return (await loadUnfinished(kind)) != null;
  }
}
