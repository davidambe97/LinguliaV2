/// Home dictionary paging.
///
/// Pages hold at most [kDictionaryPageSize] phrases from the current filtered
/// list. Controls appear only when that list is longer than one page.
const int kDictionaryPageSize = 15;

int dictionaryPageCount(
  int itemCount, {
  int pageSize = kDictionaryPageSize,
}) {
  if (itemCount <= 0) return 1;
  return ((itemCount - 1) ~/ pageSize) + 1;
}

int clampDictionaryPage(
  int page,
  int itemCount, {
  int pageSize = kDictionaryPageSize,
}) {
  final lastPage = dictionaryPageCount(itemCount, pageSize: pageSize) - 1;
  if (page < 0) return 0;
  if (page > lastPage) return lastPage;
  return page;
}

List<T> dictionaryPageItems<T>(
  List<T> items,
  int page, {
  int pageSize = kDictionaryPageSize,
}) {
  if (items.isEmpty) return <T>[];
  final safePage = clampDictionaryPage(page, items.length, pageSize: pageSize);
  final start = safePage * pageSize;
  final end = start + pageSize > items.length ? items.length : start + pageSize;
  return items.sublist(start, end);
}

bool dictionaryShowsPagination(
  int itemCount, {
  int pageSize = kDictionaryPageSize,
}) {
  return itemCount > pageSize;
}
