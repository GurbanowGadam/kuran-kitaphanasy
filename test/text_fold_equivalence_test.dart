// The fast foldText / foldPlaceName (2026-12-25 performance work) must give
// exactly what the original per-character versions gave: search results and
// match ranges may not change.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/world_cities.dart';
import 'package:kuran_kitaphanasy/reader/domain/quran_search.dart';

// The original implementations, kept here as the reference.
const _refBase = {
  0xe4: 0x61,
  0xe7: 0x63,
  0x148: 0x6e,
  0xf6: 0x6f,
  0x15f: 0x73,
  0xfc: 0x75,
  0xfd: 0x79,
  0x17e: 0x7a,
  0x131: 0x69,
  0x11f: 0x67,
  0xe2: 0x61,
  0xee: 0x69,
  0xfb: 0x75,
  0x2019: 0x27,
  0x2018: 0x27,
  0x2bc: 0x27,
};

String refFoldText(String text, {bool exact = false}) {
  final out = StringBuffer();
  for (final unit in text.codeUnits) {
    final c = String.fromCharCode(unit);
    var lower = c.toLowerCase();
    if (lower.length != 1) lower = c;
    final l = lower.codeUnitAt(0);
    out.writeCharCode(exact ? l : (_refBase[l] ?? l));
  }
  return out.toString();
}

void main() {
  test('foldText: every UTF-16 code unit folds as before', () {
    final all = String.fromCharCodes([for (var u = 0; u < 0x10000; u++) u]);
    expect(foldText(all), refFoldText(all));
    expect(foldText(all, exact: true), refFoldText(all, exact: true));
  });

  test('foldText: the whole meal and notes fold as before', () {
    final texts = <String>[];
    for (final name in ['translations', 'footnotes']) {
      final doc = jsonDecode(File('assets/data/$name.json').readAsStringSync());
      void collect(Object? v) {
        if (v is String) texts.add(v);
        if (v is List) v.forEach(collect);
        if (v is Map) v.values.forEach(collect);
      }

      collect(doc);
    }
    expect(texts.length, greaterThan(6000));
    for (final t in texts) {
      expect(foldText(t), refFoldText(t));
      expect(foldText(t, exact: true), refFoldText(t, exact: true));
    }
  });

  test('foldPlaceName: every city name and alternate folds as before', () {
    final json = jsonDecode(
      File('assets/namaz_wagtlary/cities.json').readAsStringSync(),
    ) as Map;
    final names = <String>[
      ...(json['countries'] as Map).values.cast<String>(),
      for (final row in json['cities'] as List) ...[
        row[1] as String,
        if (row.length > 7) ...(row[7] as List).cast<String>(),
      ],
      'İstanbul',
      'AŞGABAT',
      'Türkmenabat',
      'Straße',
      'Łódź',
      'Ə',
      'i̇',
      String.fromCharCodes([for (var u = 0x20; u < 0x2000; u++) u]),
    ];
    for (final n in names) {
      expect(foldPlaceName(n), refFoldPlaceName(n), reason: n);
    }
  });
}

String refFoldPlaceName(String text) {
  final out = StringBuffer();
  for (final rune in text.replaceAll('İ', 'i').toLowerCase().runes) {
    if (rune == 0x307) continue;
    final c = String.fromCharCode(rune);
    out.write(refPlaceFolds[c] ?? c);
  }
  return out.toString();
}

/// Filled from the app's own table (the table itself is not under test).
final refPlaceFolds = placeNameFoldsForTest;
