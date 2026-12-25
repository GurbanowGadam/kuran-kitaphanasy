/// Full-text search over the Türkmen meal and its notes (no Arabic yet).
/// Pure Dart: no Flutter, fully unit-tested. Never alters source text: the
/// matched ranges index into the stored text unchanged.
library;

import 'dart:isolate';
import 'dart:typed_data';

import '../data/reader_data.dart';

/// How a search word must sit in the text.
enum SearchMatch {
  /// At the start of a word: "namaz" finds "namazy", "namazlaryňyz"
  /// (Türkmen adds endings), but "aza" does not find "namaz".
  wordStart('Sözüň başy'),

  /// The whole word only: "namaz" finds "namaz", not "namazy".
  wholeWord('Doly söz'),

  /// Anywhere, also inside words.
  anywhere('Islendik ýeri');

  const SearchMatch(this.label);
  final String label;
}

/// Which texts are searched.
enum SearchScope {
  all('Hemmesi'),
  meal('Terjime'),
  notes('Düşündiriş');

  const SearchScope(this.label);
  final String label;
}

/// What one result is.
enum SearchHitKind { meal, note }

class QuranSearchOptions {
  const QuranSearchOptions({
    this.match = SearchMatch.wordStart,
    this.scope = SearchScope.all,
    this.exactLetters = false,
    this.surah,
  });

  final SearchMatch match;
  final SearchScope scope;

  /// When false (default) ä/a, ç/c, ň/n, ö/o, ş/s, ü/u, ý/y, ž/z count as
  /// the same letter, so a keyboard without Türkmen letters still finds them.
  final bool exactLetters;

  /// Only this surah, or all when null.
  final int? surah;

  QuranSearchOptions copyWith({
    SearchMatch? match,
    SearchScope? scope,
    bool? exactLetters,
    int? Function()? surah,
  }) => QuranSearchOptions(
    match: match ?? this.match,
    scope: scope ?? this.scope,
    exactLetters: exactLetters ?? this.exactLetters,
    surah: surah == null ? this.surah : surah(),
  );

  @override
  bool operator ==(Object other) =>
      other is QuranSearchOptions &&
      other.match == match &&
      other.scope == scope &&
      other.exactLetters == exactLetters &&
      other.surah == surah;

  @override
  int get hashCode => Object.hash(match, scope, exactLetters, surah);
}

/// One matching meal group or note.
class QuranSearchHit {
  const QuranSearchHit({
    required this.kind,
    required this.block,
    required this.text,
    required this.ranges,
    this.noteId,
  });

  final SearchHitKind kind;

  /// The meal group the hit belongs to (a note's own group for notes).
  final TranslationBlock block;
  final String? noteId;

  /// The stored text that matched, unchanged.
  final String text;

  /// Sorted, non-overlapping [start, end) ranges of every match in [text].
  final List<(int, int)> ranges;

  int get surah => block.surah;
  VerseRef get firstVerse => VerseRef(block.surah, block.fromAyah);
}

/// A part of an excerpt; [match] parts are highlighted.
typedef SearchSpan = ({String text, bool match});

class QuranSearchResult {
  const QuranSearchResult({
    required this.query,
    required this.hits,
    required this.perSurah,
    required this.matches,
    this.verse,
    this.surahs = const [],
    this.problem,
  });

  static const empty = QuranSearchResult(
    query: QuranQuery.empty,
    hits: [],
    perSurah: {},
    matches: 0,
  );

  final QuranQuery query;

  /// In Quran order; meal groups before their notes.
  final List<QuranSearchHit> hits;

  /// Hits per surah over the whole Quran (before the surah filter), so the
  /// filter can list where the words occur.
  final Map<int, int> perSurah;

  /// Total occurrences in [hits].
  final int matches;

  /// "2:255" typed: the verse to open directly, when it exists.
  final VerseRef? verse;

  /// Surahs whose name fits the query, to open them directly.
  final List<int> surahs;

  /// Türkmen explanation when the query cannot be searched.
  final String? problem;

  int get mealCount => hits.where((h) => h.kind == SearchHitKind.meal).length;
  int get noteCount => hits.length - mealCount;
}

/// A parsed query: words (all must occur) and quoted phrases.
class QuranQuery {
  const QuranQuery(this.raw, this.terms);
  static const empty = QuranQuery('', []);

  final String raw;

  /// Each term is a word or a quoted phrase, already folded.
  final List<String> terms;

  bool get isEmpty => terms.isEmpty;
}

const minTermLength = 2;

/// Lower-cases (one code unit for one, so ranges map back to the source)
/// and, unless [exact], folds Türkmen letters to their base letter.
String foldText(String text, {bool exact = false}) {
  // Hot path (the search index folds ~5 million code units): ASCII is
  // lower-cased inline, every other unit is folded once and remembered.
  // Same result as folding each unit on its own (text_fold_equivalence_test).
  final n = text.length;
  final out = Uint16List(n);
  final memo = exact ? _exactMemo : _foldMemo;
  for (var i = 0; i < n; i++) {
    final u = text.codeUnitAt(i);
    if (u < 0x80) {
      out[i] = u >= 0x41 && u <= 0x5a ? u + 0x20 : u;
    } else {
      // 0 = not folded yet (no unit at or above 0x80 folds to 0).
      var f = memo[u];
      if (f == 0) memo[u] = f = _fold(u, exact);
      out[i] = f;
    }
  }
  return String.fromCharCodes(out);
}

final _foldMemo = Uint16List(0x10000), _exactMemo = Uint16List(0x10000);

/// Each text folded, then folded exactly: `[f0, e0, f1, e1, …]`.
List<String> foldTexts(List<String> texts) => [
  for (final t in texts) ...[foldText(t), foldText(t, exact: true)],
];

/// [foldTexts] in a background isolate.
Future<List<String>> foldTextsInBackground(List<String> texts) =>
    Isolate.run(() => foldTexts(texts), debugName: 'quran-search-index');

int _fold(int unit, bool exact) {
  final c = String.fromCharCode(unit);
  var lower = c.toLowerCase();
  if (lower.length != 1) lower = c; // keep 1:1 offsets (e.g. İ → i̇)
  final l = lower.codeUnitAt(0);
  if (exact) return l;
  return _base[l] ?? l;
}

const _base = {
  0xe4: 0x61, // ä
  0xe7: 0x63, // ç
  0x148: 0x6e, // ň
  0xf6: 0x6f, // ö
  0x15f: 0x73, // ş
  0xfc: 0x75, // ü
  0xfd: 0x79, // ý
  0x17e: 0x7a, // ž
  0x131: 0x69, // ı
  0x11f: 0x67, // ğ
  0xe2: 0x61, // â
  0xee: 0x69, // î
  0xfb: 0x75, // û
  0x2019: 0x27, // ’
  0x2018: 0x27, // ‘
  0x2bc: 0x27, // ʼ
};

bool _isLetter(int unit) {
  if (unit >= 0x30 && unit <= 0x39) return true;
  if (unit >= 0x61 && unit <= 0x7a) return true;
  if (unit >= 0x41 && unit <= 0x5a) return true;
  return unit >= 0xc0 && unit != 0xd7 && unit != 0xf7 && unit < 0x2000;
}

/// Splits the typed text: "quoted words" stay one phrase, the rest are words.
QuranQuery parseQuery(String raw, {bool exact = false}) {
  final terms = <String>[];
  final quoted = RegExp(r'["«“„]([^"»”“]*)["»”“]?');
  var rest = raw;
  for (final m in quoted.allMatches(raw)) {
    final phrase = m.group(1)!.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (phrase.isNotEmpty) terms.add(foldText(phrase, exact: exact));
  }
  rest = raw.replaceAll(quoted, ' ');
  for (final word in rest.split(RegExp(r'[\s,;]+'))) {
    final w = word.replaceAll(
      RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true),
      '',
    );
    if (w.isNotEmpty) terms.add(foldText(w, exact: exact));
  }
  // Drop repeats; longest first so one match does not hide a longer one.
  final unique = terms.toSet().toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return QuranQuery(raw.trim(), unique);
}

final _verseRef = RegExp(r'^\s*(\d{1,3})\s*[:.\s/]\s*(\d{1,3})\s*$');

/// The searchable texts of one [ReaderData], folded once.
class QuranSearchIndex {
  QuranSearchIndex._(this.data, this._entries);

  factory QuranSearchIndex(ReaderData data) {
    final cached = _cache[data];
    if (cached != null) return cached;
    final raw = _rawEntries(data);
    return _cache[data] = QuranSearchIndex._(data, [
      for (final e in raw)
        _Entry(
          e.$1,
          e.$2,
          e.$3,
          e.$4,
          foldText(e.$4),
          foldText(e.$4, exact: true),
        ),
    ]);
  }

  /// The index if it is built, or can be built at once (small data, as in
  /// tests); else null, and [load] builds it.
  static QuranSearchIndex? ready(ReaderData data) {
    final cached = _cache[data];
    if (cached != null) return cached;
    return _textLength(data) < _backgroundFrom ? QuranSearchIndex(data) : null;
  }

  /// Builds the index with the folding (millions of characters) done in
  /// [fold], by default a background isolate, so the UI never stalls.
  static Future<QuranSearchIndex> load(
    ReaderData data, {
    Future<List<String>> Function(List<String> texts)? fold,
  }) async {
    final cached = ready(data);
    if (cached != null) return cached;
    final raw = _rawEntries(data);
    final folded = await (fold ?? foldTextsInBackground)([
      for (final e in raw) e.$4,
    ]);
    final again = _cache[data];
    if (again != null) return again;
    return _cache[data] = QuranSearchIndex._(data, [
      for (var i = 0; i < raw.length; i++)
        _Entry(
          raw[i].$1,
          raw[i].$2,
          raw[i].$3,
          raw[i].$4,
          folded[2 * i],
          folded[2 * i + 1],
        ),
    ]);
  }

  static const _backgroundFrom = 200000;

  static int _textLength(ReaderData data) {
    var n = 0;
    for (final b in data.translations) {
      n += b.text.length;
    }
    for (final t in data.footnotes.values) {
      n += t.length;
    }
    return n;
  }

  static List<(SearchHitKind, TranslationBlock, String?, String)> _rawEntries(
    ReaderData data,
  ) {
    final blockOfNote = <String, TranslationBlock>{};
    for (final b in data.translations) {
      for (final id in b.footnoteIds) {
        blockOfNote.putIfAbsent(id, () => b);
      }
    }
    return [
      for (final b in data.translations) ...[
        (SearchHitKind.meal, b, null, b.text),
        // A note shared by several groups is listed once, at its first.
        for (final id in b.footnoteIds)
          if (identical(blockOfNote[id], b))
            (SearchHitKind.note, b, id, data.footnotes[id]!),
      ],
    ];
  }

  static final _cache = Expando<QuranSearchIndex>('quran-search');

  final ReaderData data;
  final List<_Entry> _entries;

  QuranSearchResult search(
    String raw, {
    QuranSearchOptions options = const QuranSearchOptions(),
  }) {
    final exact = options.exactLetters;
    final ref = _verseRef.firstMatch(raw);
    VerseRef? verse;
    if (ref != null) {
      final s = int.parse(ref.group(1)!), a = int.parse(ref.group(2)!);
      final exists = data.translations.any(
        (b) => b.surah == s && a >= b.fromAyah && a <= b.toAyah,
      );
      if (exists) verse = VerseRef(s, a);
    }
    final query = parseQuery(raw, exact: exact);
    final surahs = _surahsNamed(raw);
    if (query.isEmpty) {
      return QuranSearchResult(
        query: query,
        hits: const [],
        perSurah: const {},
        matches: 0,
        verse: verse,
        surahs: surahs,
      );
    }
    if (verse == null && query.terms.every((t) => t.length < minTermLength)) {
      return QuranSearchResult(
        query: query,
        hits: const [],
        perSurah: const {},
        matches: 0,
        surahs: surahs,
        problem: 'Azyndan iki harp ýazyň.',
      );
    }
    final terms = [
      for (final t in query.terms)
        if (t.length >= minTermLength) t,
    ];
    final hits = <QuranSearchHit>[];
    final perSurah = <int, int>{};
    var matches = 0;
    for (final e in _entries) {
      if (options.scope == SearchScope.meal && e.kind != SearchHitKind.meal) {
        continue;
      }
      if (options.scope == SearchScope.notes && e.kind != SearchHitKind.note) {
        continue;
      }
      final hay = exact ? e.exact : e.folded;
      final ranges = <(int, int)>[];
      var all = true;
      for (final t in terms) {
        final found = _find(hay, t, options.match);
        if (found.isEmpty) {
          all = false;
          break;
        }
        ranges.addAll(found);
      }
      if (!all) continue;
      perSurah.update(e.block.surah, (n) => n + 1, ifAbsent: () => 1);
      if (options.surah != null && e.block.surah != options.surah) continue;
      final merged = _merge(ranges);
      matches += merged.length;
      hits.add(
        QuranSearchHit(
          kind: e.kind,
          block: e.block,
          noteId: e.noteId,
          text: e.text,
          ranges: merged,
        ),
      );
    }
    return QuranSearchResult(
      query: query,
      hits: hits,
      perSurah: perSurah,
      matches: matches,
      verse: verse,
      surahs: surahs,
    );
  }

  /// Surahs whose Türkmen name starts like the query ("bakar" → Bakara).
  List<int> _surahsNamed(String raw) {
    final q = _nameKey(raw);
    if (q.length < 3) return const [];
    return [
      for (final e in data.names.entries)
        if (_nameKey(e.value).startsWith(q)) e.key,
    ];
  }

  static String _nameKey(String s) =>
      foldText(s).replaceAll(RegExp(r'[^a-z0-9]'), '');

  static List<(int, int)> _find(String hay, String term, SearchMatch match) {
    final out = <(int, int)>[];
    var from = 0;
    while (true) {
      final at = hay.indexOf(term, from);
      if (at < 0) break;
      final end = at + term.length;
      final startOk =
          match == SearchMatch.anywhere ||
          at == 0 ||
          !_isLetter(hay.codeUnitAt(at - 1));
      final endOk =
          match != SearchMatch.wholeWord ||
          end == hay.length ||
          !_isLetter(hay.codeUnitAt(end));
      if (startOk && endOk) out.add((at, end));
      from = at + 1;
    }
    return out;
  }

  static List<(int, int)> _merge(List<(int, int)> ranges) {
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    final out = <(int, int)>[];
    for (final r in ranges) {
      if (out.isNotEmpty && r.$1 <= out.last.$2) {
        final last = out.removeLast();
        out.add((last.$1, r.$2 > last.$2 ? r.$2 : last.$2));
      } else {
        out.add(r);
      }
    }
    return out;
  }
}

class _Entry {
  _Entry(
    this.kind,
    this.block,
    this.noteId,
    this.text,
    this.folded,
    this.exact,
  );
  final SearchHitKind kind;
  final TranslationBlock block;
  final String? noteId;
  final String text, folded, exact;
}

/// The text cut into plain and matched parts. With [around] set, only a
/// window of about that many characters around the first match is kept,
/// widened to word boundaries and marked with "…".
List<SearchSpan> searchSpans(
  String text,
  List<(int, int)> ranges, {
  int? around,
}) {
  var from = 0, to = text.length;
  if (around != null && text.length > around && ranges.isNotEmpty) {
    final first = ranges.first;
    from = (first.$1 - around ~/ 3).clamp(0, text.length);
    to = (from + around).clamp(0, text.length);
    if (to - from < around) from = (to - around).clamp(0, text.length);
    // Do not cut words in half.
    while (from > 0 && text.codeUnitAt(from - 1) != 0x20) {
      from--;
    }
    while (to < text.length && text.codeUnitAt(to) != 0x20) {
      to++;
    }
  }
  final spans = <SearchSpan>[];
  if (from > 0) spans.add((text: '…', match: false));
  var at = from;
  for (final (s, e) in ranges) {
    if (e <= from || s >= to) continue;
    final start = s < from ? from : s, end = e > to ? to : e;
    if (start > at) spans.add((text: text.substring(at, start), match: false));
    spans.add((text: text.substring(start, end), match: true));
    at = end;
  }
  if (at < to) spans.add((text: text.substring(at, to), match: false));
  if (to < text.length) spans.add((text: '…', match: false));
  return spans;
}

/// Where any word of [query] occurs in [text], for marking the opened page
/// (unlike [QuranSearchIndex.search], one word is enough).
List<(int, int)> markRanges(
  String text,
  QuranQuery query,
  QuranSearchOptions options,
) {
  if (query.isEmpty) return const [];
  final hay = foldText(text, exact: options.exactLetters);
  return QuranSearchIndex._merge([
    for (final t in query.terms)
      if (t.length >= minTermLength)
        ...QuranSearchIndex._find(hay, t, options.match),
  ]);
}
