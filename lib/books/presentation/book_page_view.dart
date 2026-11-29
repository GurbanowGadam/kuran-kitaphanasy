import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

import '../domain/book_document.dart';

/// One printed page: blocks in order, then its footnotes.
class BookPageView extends StatelessWidget {
  const BookPageView({
    super.key,
    required this.document,
    required this.page,
    required this.fontSize,
    this.highlight = '',
    this.continuous = false,
  });
  final BookDocument document;
  final BookPage page;
  final double fontSize;
  final String highlight;

  /// True in the top-to-bottom reading mode: the page is one item of a
  /// long list and does not scroll on its own.
  final bool continuous;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Measured once here and passed down to images and the page footer.
    builder: (context, constraints) => _build(
      context,
      (constraints.maxWidth - 40).clamp(0.0, 680.0),
      constraints.maxHeight,
    ),
  );

  Widget _build(BuildContext context, double maxWidth, double maxHeight) {
    final colors = Theme.of(context).colorScheme;
    final body = TextStyle(
      fontFamily: 'NotoSerif',
      fontSize: fontSize,
      height: 1.55,
      color: colors.onSurface,
    );
    final scale = fontSize / document.bodySize;
    final content = [
      for (final block in page.blocks)
        _block(context, block, body, scale, maxWidth),
    ];
    // Footnotes and the page number sit at the foot of the page, as in the
    // printed book, however little text the page has.
    final footer = Column(
      key: Key('book-page-footer-${page.number}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (page.notes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 96,
              child: Divider(color: colors.outline, height: 16),
            ),
          ),
          for (final note in page.notes)
            _note(context, note, body, scale, maxWidth),
        ],
        const SizedBox(height: 16),
        Text(
          '— ${page.number} —',
          key: Key('book-page-number-${page.number}'),
          textAlign: TextAlign.center,
          style: context.text.bodySmall,
        ),
      ],
    );
    Widget column(List<Widget> children) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
    if (continuous) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: column([
          ...content,
          footer,
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
        ]),
      );
    }
    // At least one screen tall, with the footer pushed to the bottom.
    return SingleChildScrollView(
      key: PageStorageKey('book-scroll-${page.number}'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (maxHeight - 36).clamp(0.0, double.infinity),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            column(content),
            column([footer]),
          ],
        ),
      ),
    );
  }

  Widget _block(
    BuildContext context,
    BookBlock block,
    TextStyle body,
    double scale,
    double maxWidth,
  ) {
    final colors = Theme.of(context).colorScheme;
    return switch (block) {
      BookHeading(:final text, :final size) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
        child: Text.rich(
          _highlighted(text, const TextStyle(), context),
          textAlign: TextAlign.center,
          style: body.copyWith(
            fontSize: fontSize * (size > document.bodySize * 1.2 ? 1.2 : 1.08),
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: colors.primary,
          ),
        ),
      ),
      BookImage() => _image(context, block, scale, maxWidth),
      BookParagraph() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(
          _paragraph(context, block, body),
          textAlign: switch (block.align) {
            BookAlign.center => TextAlign.center,
            BookAlign.verse => TextAlign.start,
            BookAlign.justify => TextAlign.justify,
          },
        ),
      ),
    };
  }

  Widget _image(
    BuildContext context,
    BookImage image,
    double scale,
    double maxWidth,
  ) {
    final colors = Theme.of(context).colorScheme;
    final ink = image.kind == BookImageKind.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Builder(
        builder: (context) {
          final width = (image.width * scale).clamp(0.0, maxWidth);
          final picture = Image.asset(
            image.asset,
            width: width,
            height: width * image.height / image.width,
            fit: BoxFit.contain,
            color: ink ? colors.onSurface : null,
            colorBlendMode: ink ? BlendMode.srcIn : null,
            filterQuality: FilterQuality.medium,
            semanticLabel: image.alt.isEmpty
                ? (ink ? 'Arapça ýazgy' : 'Surat')
                : image.alt,
            errorBuilder: (_, _, _) => Text(
              'Surat ýüklenmedi.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),
          );
          return Center(
            child: ink
                ? picture
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: picture,
                  ),
          );
        },
      ),
    );
  }

  Widget _note(
    BuildContext context,
    BookNote note,
    TextStyle body,
    double scale,
    double maxWidth,
  ) {
    final colors = Theme.of(context).colorScheme;
    final small = body.copyWith(
      fontSize: fontSize * .78,
      height: 1.45,
      color: colors.onSurfaceVariant,
    );
    return Padding(
      key: Key('book-note-${page.number}-${note.label}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: fontSize * 1.6,
            child: Text(
              note.label,
              style: small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final block in note.blocks)
                  switch (block) {
                    BookImage() => Align(
                      alignment: Alignment.centerLeft,
                      child: _image(
                        context,
                        block,
                        scale * 1.15,
                        maxWidth - fontSize * 1.6,
                      ),
                    ),
                    BookParagraph() => Text.rich(
                      _paragraph(context, block, small),
                    ),
                    BookHeading(:final text) => Text(text, style: small),
                  },
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextSpan _paragraph(
    BuildContext context,
    BookParagraph block,
    TextStyle base,
  ) {
    final colors = Theme.of(context).colorScheme;
    return TextSpan(
      style: base,
      children: [
        if (!block.continues && block.align == BookAlign.justify)
          WidgetSpan(child: SizedBox(width: (base.fontSize ?? 16) * 1.3)),
        for (final span in block.spans)
          if (span.sup)
            WidgetSpan(
              alignment: PlaceholderAlignment.top,
              child: Text(
                span.text,
                style: TextStyle(
                  fontFamily: 'NotoSerif',
                  fontSize: (base.fontSize ?? 16) * .62,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            )
          else
            _highlighted(
              span.text,
              TextStyle(
                fontWeight: span.bold ? FontWeight.w700 : null,
                fontStyle: span.italic ? FontStyle.italic : null,
              ),
              context,
            ),
      ],
    );
  }

  /// [text] with every case-insensitive occurrence of [highlight] marked.
  TextSpan _highlighted(String text, TextStyle style, BuildContext context) {
    final needle = highlight.toLowerCase();
    if (needle.length < 2) return TextSpan(text: text, style: style);
    final hay = text.toLowerCase();
    final colors = Theme.of(context).colorScheme;
    final mark = style.copyWith(
      backgroundColor: colors.tertiaryContainer,
      color: colors.onTertiaryContainer,
    );
    final parts = <TextSpan>[];
    var from = 0;
    while (true) {
      final at = hay.indexOf(needle, from);
      if (at < 0) break;
      if (at > from) parts.add(TextSpan(text: text.substring(from, at)));
      parts.add(
        TextSpan(text: text.substring(at, at + needle.length), style: mark),
      );
      from = at + needle.length;
    }
    if (parts.isEmpty) return TextSpan(text: text, style: style);
    if (from < text.length) parts.add(TextSpan(text: text.substring(from)));
    return TextSpan(style: style, children: parts);
  }
}
