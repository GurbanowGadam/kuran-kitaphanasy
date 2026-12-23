import 'package:flutter/material.dart';

import '../data/reader_data.dart';

/// PDF pages (of the owner's mushaf) that make up reader [page]: one, or
/// both opening pages for the merged first page. Empty when unknown.
List<int> mushafPdfPages(ReaderData data, QuranPage page) {
  if (page.pdfPage case final int pdf) return [pdf];
  final keys = {for (final v in page.verses) v.key};
  final pages = [
    for (final s in data.sourcePages)
      if (keys.contains(s.verses.first.key)) s.pdfPage,
  ];
  return pages.contains(null) ? const [] : pages.cast<int>();
}

String mushafAsset(int pdfPage) =>
    'assets/mushaf/pages/p${pdfPage.toString().padLeft(3, '0')}.webp';

/// Width / height of a rendered mushaf page (1048 × 1516).
const mushafAspect = 1048 / 1516;

/// The printed mushaf page as it is: an unchanged picture of the source PDF
/// page, fitted whole, no zoom. Fail-closed: a missing picture shows a
/// Türkmen message, never substitute text.
class MushafPage extends StatelessWidget {
  const MushafPage({super.key, required this.data, required this.page});

  final ReaderData data;
  final QuranPage page;

  @override
  Widget build(BuildContext context) {
    final pdfPages = mushafPdfPages(data, page);
    if (pdfPages.isEmpty) return const _MushafMissing();
    return Directionality(
      // The opening spread reads right to left, as in the printed book.
      textDirection: TextDirection.rtl,
      child: Row(
        key: Key('mushaf-page-${page.id}'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final pdf in pdfPages)
            Flexible(
              child: AspectRatio(
                aspectRatio: mushafAspect,
                child: Image.asset(
                  mushafAsset(pdf),
                  key: Key('mushaf-image-$pdf'),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  semanticLabel: 'Mushaf sahypasy ${page.id}',
                  errorBuilder: (_, _, _) => const _MushafMissing(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MushafMissing extends StatelessWidget {
  const _MushafMissing();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Mushaf sahypasy ýüklenmedi. Arapça ýa-da Türkmençe görnüşi saýlaň.',
        key: Key('mushaf-missing'),
        textAlign: TextAlign.center,
      ),
    ),
  );
}
