import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/features/home/dictionary_pagination.dart';
import 'package:LingoMate/features/home/home_dashboard.dart';
import 'package:LingoMate/theme/app_theme.dart';

void main() {
  test('keeps at most 15 phrases on a page', () {
    final items = List<int>.generate(16, (index) => index);
    expect(dictionaryPageItems(items, 0), hasLength(15));
    expect(dictionaryPageItems(items, 1), [15]);
    expect(dictionaryShowsPagination(15), isFalse);
    expect(dictionaryShowsPagination(16), isTrue);
  });

  test('moves back when the current page becomes empty', () {
    expect(clampDictionaryPage(1, 16), 1);
    expect(clampDictionaryPage(1, 15), 0);
    expect(dictionaryPageItems(List<int>.generate(15, (index) => index), 1),
        hasLength(15));
  });

  test('recalculates after search or filter shrinks the list', () {
    expect(clampDictionaryPage(1, 4), 0);
    expect(dictionaryShowsPagination(4), isFalse);
    expect(dictionaryPageCount(0), 1);
    expect(clampDictionaryPage(3, 0), 0);
  });

  testWidgets('right arrow goes forward and left arrow goes back',
      (tester) async {
    var page = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: LinguliaThemes.cosmicLight,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return DictionaryPager(
                page: page,
                pageCount: 2,
                onPrevious: page > 0 ? () => setState(() => page -= 1) : null,
                onNext: page < 1 ? () => setState(() => page += 1) : null,
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_dictionary_page_next')));
    await tester.pump();
    expect(find.text('2 / 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home_dictionary_page_prev')));
    await tester.pump();
    expect(find.text('1 / 2'), findsOneWidget);
  });
}
