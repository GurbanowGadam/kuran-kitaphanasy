import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/reader/data/reader_data.dart';
import 'package:kuran_kitaphanasy/reader/domain/quran_search.dart';

void main() {
  final data = ReaderData.fromDocuments({
    for (final name in ReaderData.datasets)
      name: jsonDecode(File('assets/data/$name.json').readAsStringSync()),
  });
  final index = QuranSearchIndex(data);
  const meal = QuranSearchOptions(scope: SearchScope.meal);

  test('folding keeps offsets and joins Türkmen letters to base letters', () {
    expect(foldText('ÝÜŞÄÇŇÖŽ'), 'yusacnoz');
    expect(foldText('ÝÜŞ', exact: true), 'ýüş');
    for (final s in ['İstanbul', 'Äli-Ymran', 'ýagşylyk']) {
      expect(foldText(s).length, s.length);
    }
  });

  test('the real index is built in the background, same results', () async {
    // A second copy of the data, so the synchronous index is not reused.
    final copy = ReaderData.fromDocuments({
      for (final name in ReaderData.datasets)
        name: jsonDecode(File('assets/data/$name.json').readAsStringSync()),
    });
    expect(QuranSearchIndex.ready(copy), isNull);
    var folded = 0;
    final built = await QuranSearchIndex.load(
      copy,
      fold: (texts) async {
        folded = texts.length;
        return foldTexts(texts);
      },
    );
    expect(folded, greaterThan(5000));
    expect(identical(QuranSearchIndex.ready(copy), built), isTrue);
    for (final q in ['namaz', 'sabyr', 'Allah', 'ýagşylyk', '2:255']) {
      final a = index.search(q), b = built.search(q);
      expect(b.matches, a.matches, reason: q);
      expect(
        [for (final h in b.hits) '${h.block.surah}:${h.block.fromAyah}'],
        [for (final h in a.hits) '${h.block.surah}:${h.block.fromAyah}'],
        reason: q,
      );
    }
  });

  test('query: words and quoted phrases, repeats dropped', () {
    final q = parseQuery(' Namaz  «sabyr edijiler»,  namaz ');
    expect(q.terms, ['sabyr edijiler', 'namaz']);
    expect(parseQuery('').isEmpty, isTrue);
  });

  test('word start finds endings; whole word and anywhere differ', () {
    final start = index.search('namaz', options: meal);
    expect(start.hits.length, 93);
    expect(start.hits.every((h) => h.kind == SearchHitKind.meal), isTrue);
    final whole = index.search(
      'namaz',
      options: meal.copyWith(match: SearchMatch.wholeWord),
    );
    expect(whole.hits.length, 33);
    final anywhere = index.search(
      'namaz',
      options: meal.copyWith(match: SearchMatch.anywhere),
    );
    expect(anywhere.hits.length, greaterThanOrEqualTo(start.hits.length));
    // "aza" never starts a word of "namaz".
    final inside = index.search('amaz', options: meal);
    expect(inside.hits, isEmpty);
    // Each range covers the source text, which is never changed.
    for (final h in start.hits) {
      for (final (s, e) in h.ranges) {
        expect(foldText(h.text.substring(s, e)), startsWith('namaz'));
      }
      expect(h.text, h.block.text);
    }
    // Quran order.
    final order = [
      for (final h in start.hits) h.block.surah * 1000 + h.block.fromAyah,
    ];
    expect(order, [...order]..sort());
  });

  test('without Türkmen letters still finds them, unless exact', () {
    final plain = index.search('suresi', options: meal);
    final real = index.search('süresi', options: meal);
    expect(plain.hits.length, real.hits.length);
    expect(plain.hits, isNotEmpty);
    final exact = index.search(
      'suresi',
      options: meal.copyWith(exactLetters: true),
    );
    expect(exact.hits.length, lessThan(plain.hits.length));
  });

  test('all words must occur in the same group; phrase keeps word order', () {
    final one = index.search('namaz', options: meal).hits.length;
    final both = index.search('namaz zekat', options: meal);
    expect(both.hits.length, inInclusiveRange(1, one - 1));
    for (final h in both.hits) {
      final t = foldText(h.text);
      expect(t.contains('namaz') && t.contains('zekat'), isTrue);
    }
    final phrase = index.search('"namaz okaň"', options: meal);
    for (final h in phrase.hits) {
      expect(foldText(h.text), contains('namaz okan'));
    }
  });

  test('notes are searched and filtered; surah filter keeps the counts', () {
    final all = index.search('namaz');
    expect(all.noteCount, greaterThan(0));
    expect(all.mealCount, 93);
    final notes = index.search(
      'namaz',
      options: const QuranSearchOptions(scope: SearchScope.notes),
    );
    expect(notes.hits.length, all.noteCount);
    for (final h in notes.hits) {
      expect(h.block.footnoteIds, contains(h.noteId));
      expect(h.text, data.footnotes[h.noteId]);
    }
    final bakara = index.search(
      'namaz',
      options: const QuranSearchOptions(surah: 2),
    );
    expect(bakara.hits.every((h) => h.surah == 2), isTrue);
    expect(bakara.hits.length, all.perSurah[2]);
    expect(bakara.perSurah, all.perSurah);
  });

  test('verse reference and surah names open directly', () {
    final r = index.search('2:255');
    expect((r.verse!.surah, r.verse!.ayah), (2, 255));
    expect(index.search('2 255').verse?.ayah, 255);
    expect(index.search('2:999').verse, isNull);
    expect(index.search('bakar').surahs, [2]);
    expect(index.search('ali ymran').surahs, [3]);
    expect(index.search('a').problem, 'Azyndan iki harp ýazyň.');
  });

  test('excerpt cuts at words around the first match', () {
    const text = 'Bir iki üç dört bäş alty ýedi sekiz dokuz on';
    final spans = searchSpans(text, [(25, 29)], around: 12);
    expect(spans.first.text, '…');
    expect(spans.last.text, '…');
    expect(spans.where((s) => s.match).single.text, 'ýedi');
    final whole = searchSpans(text, [(0, 3), (25, 29)]);
    expect(whole.map((s) => s.text).join(), text);
  });
}
