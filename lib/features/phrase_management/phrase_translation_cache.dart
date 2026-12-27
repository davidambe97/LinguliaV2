import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'phraseTranslation.cache.v1';
const _maxEntries = 200;

/// Remembers successful translations so the same text is not requested again.
class PhraseTranslationCache {
  PhraseTranslationCache._();

  static final PhraseTranslationCache instance = PhraseTranslationCache._();

  final Map<String, String> _memory = {};
  final Map<String, Future<String>> _inflight = {};
  bool _loaded = false;

  String keyFor(String text, String target, String? source) =>
      '${text.trim().toLowerCase()}\u001f${(source ?? '').trim().toLowerCase()}\u001f${target.trim().toLowerCase()}';

  Future<String?> read(String key) async {
    await _ensureLoaded();
    return _memory[key];
  }

  Future<String> remember(String key, Future<String> Function() fetch) {
    final existing = _inflight[key];
    if (existing != null) return existing;
    final pending = () async {
      final cached = await read(key);
      if (cached != null) return cached;
      final value = await fetch();
      await write(key, value);
      return value;
    }();
    _inflight[key] = pending;
    return pending.whenComplete(() {
      if (identical(_inflight[key], pending)) _inflight.remove(key);
    });
  }

  Future<void> write(String key, String value) async {
    await _ensureLoaded();
    _memory.remove(key);
    _memory[key] = value;
    while (_memory.length > _maxEntries) {
      _memory.remove(_memory.keys.first);
    }
    await _persist();
  }

  Future<void> resetForTest() async {
    _memory.clear();
    _inflight.clear();
    _loaded = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is String) {
          _memory[entry.key as String] = entry.value as String;
        }
      }
    } catch (_) {
      // Memory cache still works if preferences are unavailable.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_memory));
    } catch (_) {}
  }
}
