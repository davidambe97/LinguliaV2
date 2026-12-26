import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/shared/storage/language_collection_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('readCodes starts with General and does not invent languages', () async {
    expect(await LanguageCollectionStore.readCodes(), ['General']);
  });

  test('addLanguageCode writes the existing languageList key', () async {
    expect(await LanguageCollectionStore.addLanguageCode('es'), isNull);
    expect(await LanguageCollectionStore.readCodes(), ['General', 'ES']);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('languageList'), ['General', 'ES']);
  });

  test('addLanguageCode rejects invalid or duplicate codes', () async {
    expect(
      await LanguageCollectionStore.addLanguageCode('Spanish'),
      'Enter a 2-letter language code.',
    );
    expect(await LanguageCollectionStore.addLanguageCode('FR'), isNull);
    expect(
      await LanguageCollectionStore.addLanguageCode('fr'),
      'That collection already exists.',
    );
  });
}
