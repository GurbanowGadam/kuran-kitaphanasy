import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/book_document.dart';

/// Loads bundled books. Any schema deviation throws, so the reader shows a
/// Türkmen error with retry instead of partial or guessed text.
class ShelfRepository {
  ShelfRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  final _cache = <String, Future<BookDocument>>{};

  Future<BookDocument> load(ShelfBook book) =>
      _cache.putIfAbsent(book.id, () async {
        try {
          final raw = await _bundle.loadString(book.asset, cache: false);
          return parseBookDocument(jsonDecode(raw), book: book);
        } catch (_) {
          // A transient failure must not poison later retries.
          _cache.remove(book.id);
          rethrow;
        }
      });
}

Never _fail(String message) => throw FormatException('Kitap: $message');

T _as<T>(Object? value, String what) =>
    value is T ? value : _fail('$what nädogry');

String _text(Object? value, String what) {
  final text = _as<String>(value, what);
  if (text.trim().isEmpty) _fail('$what boş');
  return text;
}

final _assetName = RegExp(r'^p\d{3}-(n\d+-)?\d+\.(png|jpg)$');

List<BookSpan> _spans(Object? value, String what) {
  final list = _as<List>(value, what);
  if (list.isEmpty) _fail('$what boş');
  return [
    for (final raw in list)
      switch (_as<Map>(raw, what)) {
        final span => BookSpan(
          _as<String>(span['text'], '$what tekst'),
          bold: span['bold'] == true,
          italic: span['italic'] == true,
          sup: span['sup'] == true,
        ),
      },
  ];
}

BookBlock _block(Object? raw, ShelfBook book, {required bool inNote}) {
  final block = _as<Map>(raw, 'blok');
  switch (block['type']) {
    case 'heading' when !inNote:
      return BookHeading(
        _text(block['text'], 'sözbaşy'),
        size: _as<num>(block['size'], 'sözbaşy ölçegi').toDouble(),
      );
    case 'paragraph':
      return BookParagraph(
        _spans(block['spans'], 'abzas'),
        continues: inNote || block['continues'] == true,
        align: switch (block['align']) {
          null => BookAlign.justify,
          'center' => BookAlign.center,
          'verse' => BookAlign.verse,
          _ => _fail('abzas tertibi'),
        },
      );
    case 'image':
      final asset = _as<String>(block['asset'], 'surat');
      final width = _as<num>(block['width'], 'surat ini').toDouble();
      final height = _as<num>(block['height'], 'surat beýikligi').toDouble();
      if (!_assetName.hasMatch(asset) || width <= 0 || height <= 0) {
        _fail('surat');
      }
      final alt = block['alt'];
      return BookImage(
        asset: '${book.folder}/$asset',
        kind: switch (block['kind']) {
          'ink' => BookImageKind.ink,
          'photo' => BookImageKind.photo,
          _ => _fail('surat görnüşi'),
        },
        width: width,
        height: height,
        alt: alt is String ? alt : '',
      );
  }
  _fail('näbelli blok');
}

BookDocument parseBookDocument(Object? json, {required ShelfBook book}) {
  final root = _as<Map>(json, 'kök');
  if (root['schema'] != bookSchema) _fail('shema');
  if (root['id'] != book.id) _fail('kitap id');
  final pageCount = _as<int>(root['pageCount'], 'sahypa sany');
  final rawPages = _as<List>(root['pages'], 'sahypalar');
  if (pageCount < 1 || rawPages.length != pageCount) _fail('sahypa sany');

  final pages = <BookPage>[];
  var previous = 0;
  for (final rawPage in rawPages) {
    final page = _as<Map>(rawPage, 'sahypa');
    final number = _as<int>(page['number'], 'sahypa belgisi');
    if (number <= previous) _fail('sahypa tertibi');
    previous = number;
    final blocks = [
      for (final raw in _as<List>(page['blocks'], 'bloklar'))
        _block(raw, book, inNote: false),
    ];
    if (blocks.isEmpty) _fail('boş sahypa $number');
    final notes = <BookNote>[];
    for (final raw in _as<List>(page['notes'], 'dipnotlar')) {
      final note = _as<Map>(raw, 'dipnot');
      final noteBlocks = [
        for (final b in _as<List>(note['blocks'], 'dipnot bloklary'))
          _block(b, book, inNote: true),
      ];
      if (noteBlocks.isEmpty) _fail('boş dipnot');
      notes.add(BookNote(_text(note['label'], 'dipnot belgisi'), noteBlocks));
    }
    // Every raised marker on the page has exactly its footnote.
    final refs = [
      for (final b in blocks.whereType<BookParagraph>())
        for (final s in b.spans)
          if (s.sup) s.text,
    ]..sort();
    final labels = notes.map((n) => n.label).toList()..sort();
    if (refs.join('|') != labels.join('|')) _fail('dipnot belgileri $number');
    pages.add(BookPage(number, blocks, notes));
  }

  final numbers = {for (final p in pages) p.number};
  final toc = <BookTocEntry>[];
  for (final raw in _as<List>(root['toc'], 'mazmun')) {
    final entry = _as<Map>(raw, 'mazmun');
    final title = _text(entry['title'], 'mazmun ady');
    final level = _as<int>(entry['level'], 'mazmun derejesi');
    final page = _as<int>(entry['page'], 'mazmun sahypasy');
    final subtitle = entry['subtitle'];
    // Levels 0-3 that never skip a level downwards.
    final previous = toc.isEmpty ? -1 : toc.last.level;
    if (!numbers.contains(page) || level < 0 || level > 3) {
      _fail('mazmun setiri');
    }
    if (level > previous + 1) _fail('mazmun derejesi');
    if (subtitle != null && (subtitle is! String || subtitle.trim().isEmpty)) {
      _fail('mazmun goşmaça ady');
    }
    toc.add(BookTocEntry(title, level, page, subtitle: subtitle as String?));
  }
  if (toc.isEmpty) _fail('mazmun boş');

  final bodySize = _as<num>(root['bodySize'], 'esasy ölçeg').toDouble();
  if (bodySize <= 0) _fail('esasy ölçeg');
  return BookDocument(
    id: book.id,
    title: _text(root['title'], 'ady'),
    author: _text(root['author'], 'awtory'),
    bodySize: bodySize,
    pages: pages,
    toc: toc,
  );
}

/// One search result: a page and a short excerpt around the match.
class BookSearchHit {
  const BookSearchHit(this.page, this.before, this.match, this.after);
  final int page;
  final String before, match, after;
}

/// Case-insensitive search over headings, paragraphs, footnotes and image
/// captions. Returns at most [limit] hits in page order.
List<BookSearchHit> searchBook(
  BookDocument doc,
  String query, {
  int limit = 200,
}) {
  final needle = query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (needle.length < 2) return const [];
  final hits = <BookSearchHit>[];
  for (final page in doc.pages) {
    final texts = [
      for (final b in page.blocks) b.plainText,
      for (final n in page.notes) n.plainText,
    ];
    for (final text in texts) {
      final hay = text.toLowerCase();
      var from = 0;
      while (true) {
        final at = hay.indexOf(needle, from);
        if (at < 0) break;
        final start = (at - 40).clamp(0, text.length);
        final end = (at + needle.length + 60).clamp(0, text.length);
        hits.add(
          BookSearchHit(
            page.number,
            '${start > 0 ? '…' : ''}${text.substring(start, at)}',
            text.substring(at, at + needle.length),
            '${text.substring(at + needle.length, end)}${end < text.length ? '…' : ''}',
          ),
        );
        if (hits.length >= limit) return hits;
        from = at + needle.length;
      }
    }
  }
  return hits;
}
