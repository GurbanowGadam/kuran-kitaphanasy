import 'reader_models.dart';

/// Number of juz in the mushaf.
const juzCount = 30;

/// Reader page index where each juz begins (index 0 = juz 1), or null when
/// the pages cannot prove it.
///
/// The source is the Diyanet hafız layout (assets/data/pages.json): every
/// juz fills exactly 20 printed pages, so juz n (n ≥ 2) begins at the top of
/// printed page 20n − 19. The boundary is read from the source page numbers,
/// never from a separate verse table, so it always matches the page shown.
/// Fail-closed: a missing printed page or a broken order gives null, and the
/// juz list then says so instead of guessing.
List<int>? juzStartPages(List<QuranPage> pages) {
  if (pages.isEmpty) return null;
  final byPrinted = <int, int>{};
  for (var i = 0; i < pages.length; i++) {
    final printed = pages[i].printedPage;
    if (printed != null) byPrinted[printed] ??= i;
  }
  final starts = <int>[0];
  for (var n = 2; n <= juzCount; n++) {
    final index = byPrinted[20 * n - 19];
    if (index == null || index <= starts.last) return null;
    starts.add(index);
  }
  return List.unmodifiable(starts);
}

/// Juz number (1–30) that contains reader page [index].
int juzOfPage(List<int> starts, int index) {
  var juz = 1;
  for (var n = 0; n < starts.length; n++) {
    if (starts[n] <= index) juz = n + 1;
  }
  return juz;
}
