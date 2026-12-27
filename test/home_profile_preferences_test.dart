import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/home/home_profile_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults Word of the Day to General and stores a chosen collection',
      () async {
    final prefs = HomeProfilePreferences('user-1');
    expect(await prefs.loadWordCollection(), 'General');
    await prefs.saveWordCollection('es');
    expect(await prefs.loadWordCollection(), 'ES');
  });

  test('keeps profile pictures scoped to the signed-in account', () async {
    final first = HomeProfilePreferences('user-1');
    final second = HomeProfilePreferences('user-2');
    await first.savePicture(Uint8List.fromList([1, 2, 3]));
    expect(await first.loadPicture(), Uint8List.fromList([1, 2, 3]));
    expect(await second.loadPicture(), isNull);
  });
}
