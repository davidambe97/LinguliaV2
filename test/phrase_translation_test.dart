import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:LingoMate/features/phrase_management/phrase_translation.dart';

void main() {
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

  test('rejects provider errors and empty meanings', () async {
    for (final response in [
      http.Response('{}', 403),
      http.Response('{"data":{"translations":[{"translatedText":""}]}}', 200),
    ]) {
      await expectLater(
        translatePhrase('谢谢', 'en', client: MockClient((_) async => response)),
        throwsStateError,
      );
    }
  });
}
