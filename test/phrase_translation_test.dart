import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/features/phrase_management/phrase_translation.dart';
import 'package:LingoMate/features/phrase_management/phrase_translation_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PhraseTranslationCache.instance.resetForTest();
  });

  test('requests the selected main language and auto-detects the source',
      () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'translation.googleapis.com');
      expect(request.url.path, '/language/translate/v2');
      expect(jsonDecode(request.body), {
        'q': '谢谢',
        'target': 'fr',
        'format': 'text',
      });
      return http.Response(
        '{"data":{"translations":[{"translatedText":" Merci "}]}}',
        200,
      );
    });

    expect(await translatePhrase('谢谢', 'fr', client: client), 'Merci');
  });

  test('reuses a cached translation instead of requesting it again', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls += 1;
      expect(request.url.host, 'translation.googleapis.com');
      return http.Response(
        '{"data":{"translations":[{"translatedText":"Hello"}]}}',
        200,
      );
    });

    expect(await translatePhrase('Hola', 'en', client: client), 'Hello');
    expect(await translatePhrase('Hola', 'en', client: client), 'Hello');
    expect(calls, 1);
  });

  test('rejects provider errors and empty meanings', () async {
    for (final response in [
      http.Response('{}', 403),
      http.Response('{"data":{"translations":[{"translatedText":""}]}}', 200),
    ]) {
      await PhraseTranslationCache.instance.resetForTest();
      await expectLater(
        translatePhrase('谢谢', 'en', client: MockClient((_) async => response)),
        throwsStateError,
      );
    }
  });
}
