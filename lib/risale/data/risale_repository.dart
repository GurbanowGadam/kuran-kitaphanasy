import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/risale_book.dart';

/// Loads bundled Risale-i Nur books. Any schema deviation throws, so the
/// reader shows a Türkmen error with retry instead of partial text.
class RisaleRepository {
  RisaleRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  final _cache = <String, Future<RisaleDocument>>{};

  Future<RisaleDocument> load(RisaleBookInfo book) =>
      _cache.putIfAbsent(book.id, () async {
        try {
          final raw = await _bundle.loadString(book.asset, cache: false);
          return parseRisaleDocument(jsonDecode(raw), expectedId: book.id);
        } catch (_) {
          // A transient failure must not poison later retries.
          _cache.remove(book.id);
          rethrow;
        }
      });
}

Never _fail(String message) => throw FormatException('Risale: $message');

T _as<T>(Object? value, String what) =>
    value is T ? value : _fail('$what nädogry');

String _text(Object? value, String what) {
  final text = _as<String>(value, what);
  if (text.trim().isEmpty) _fail('$what boş');
  return text;
}

List<RisaleSpan> _spans(Object? value, String what) {
  final list = _as<List>(value, what);
  if (list.isEmpty) _fail('$what boş');
  return [
    for (final raw in list)
      switch (_as<Map>(raw, what)) {
        {'note': final String id} => RisaleSpan.note(id),
        final span => RisaleSpan.text(
          _as<String>(span['text'], '$what tekst'),
          bold: span['bold'] == true,
          arabic: span['arabic'] == true,
        ),
      },
  ];
}

RisaleDocument parseRisaleDocument(Object? json, {required String expectedId}) {
  final root = _as<Map>(json, 'kök');
  if (root['schema'] != risaleSchema) _fail('shema');
  if (root['id'] != expectedId) _fail('kitap id');
  final pageCount = _as<int>(root['pageCount'], 'sahypa sany');
  final rawPages = _as<List>(root['pages'], 'sahypalar');
  if (pageCount < 1 || rawPages.length != pageCount) _fail('sahypa sany');

  final pages = <RisalePage>[];
  final referenced = <String>[];
  for (final (index, rawPage) in rawPages.indexed) {
    final page = _as<Map>(rawPage, 'sahypa');
    if (page['number'] != index + 1) _fail('sahypa tertibi');
    final rawBlocks = _as<List>(page['blocks'], 'bloklar');
    if (rawBlocks.isEmpty) _fail('boş sahypa ${index + 1}');
    final blocks = <RisaleBlock>[
      for (final raw in rawBlocks)
        switch (_as<Map>(raw, 'blok')) {
          {'type': 'heading', 'text': final text} => RisaleHeading(
            _text(text, 'sözbaşy'),
          ),
          {'type': 'arabic', 'text': final text} => RisaleArabic(
            _text(text, 'arapça'),
          ),
          {'type': 'paragraph', 'continues': final bool continues} &&
              final block =>
            RisaleParagraph(
              _spans(block['spans'], 'abzas'),
              continues: continues,
            ),
          _ => _fail('näbelli blok'),
        },
    ];
    for (final block in blocks.whereType<RisaleParagraph>()) {
      referenced.addAll(block.spans.map((s) => s.note).nonNulls);
    }
    pages.add(RisalePage(index + 1, blocks));
  }

  final notes = <String, RisaleNote>{};
  for (final raw in _as<List>(root['notes'], 'bellikler')) {
    final note = _as<Map>(raw, 'bellik');
    final id = _text(note['id'], 'bellik id');
    final page = _as<int>(note['page'], 'bellik sahypasy');
    if (notes.containsKey(id)) _fail('gaýtalanýan bellik');
    notes[id] = RisaleNote(id, page, _spans(note['spans'], 'bellik'));
  }
  if (referenced.length != notes.length ||
      !referenced.toSet().containsAll(notes.keys)) {
    _fail('bellik salgylanmalary');
  }

  final toc = [
    for (final raw in _as<List>(root['toc'], 'mazmun'))
      switch (_as<Map>(raw, 'mazmun')) {
        {
          'title': final String title,
          'level': final int level,
          'page': final int page,
        }
            when page >= 1 && page <= pageCount && level >= 0 =>
          RisaleTocEntry(title, level, page),
        _ => _fail('mazmun setiri'),
      },
  ];
  if (toc.isEmpty) _fail('mazmun boş');

  return RisaleDocument(
    id: expectedId,
    title: _text(root['title'], 'ady'),
    author: _text(root['author'], 'awtory'),
    pages: pages,
    toc: toc,
    notes: notes,
  );
}
