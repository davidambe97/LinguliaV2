import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/shared/storage/language_collection_store.dart';

/// Home preferences are scoped to this account on the current device.
class HomeProfilePreferences {
  HomeProfilePreferences(this.uid);

  final String uid;

  String get _pictureKey => 'home.profilePicture.$uid';
  String get _collectionKey => 'home.wordOfDayCollection.$uid';

  Future<String> loadWordCollection() async {
    final prefs = await SharedPreferences.getInstance();
    return LanguageCollectionStore.normalizeCode(
          prefs.getString(_collectionKey) ?? '',
        ) ??
        'General';
  }

  Future<void> saveWordCollection(String code) async {
    final normalized = LanguageCollectionStore.normalizeCode(code);
    if (normalized == null) throw ArgumentError('Invalid collection');
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_collectionKey, normalized)) {
      await prefs.reload();
      throw StateError('Could not save word collection.');
    }
  }

  Future<Uint8List?> loadPicture() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_pictureKey);
    if (encoded == null) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      return null;
    }
  }

  Future<void> savePicture(Uint8List? bytes) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = bytes == null
        ? await prefs.remove(_pictureKey)
        : await prefs.setString(_pictureKey, base64Encode(bytes));
    if (!ok) {
      await prefs.reload();
      throw StateError('Could not save profile picture.');
    }
  }
}
