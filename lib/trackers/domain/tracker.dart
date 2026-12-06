/// User-defined personal trackers (Hasaplar). Pure, immutable and fully
/// validated: [decodeTrackers] rejects anything it cannot represent exactly
/// instead of guessing, so corrupt storage or a bad backup never silently
/// replaces the user's numbers.
library;

import 'dart:math' as math;

enum TrackerKind {
  /// Count up, optional round target (tesbih).
  counter('counter', 'Sanagyç'),

  /// Progress toward a required total (book pages, hatym).
  progress('progress', 'Maksada çenli'),

  /// Several remaining debts counted down (kaza namazlary).
  debt('debt', 'Bergi'),

  /// Done / not done once per day, with a streak.
  habit('habit', 'Gündelik endik');

  const TrackerKind(this.id, this.label);
  final String id, label;

  static TrackerKind? byId(Object? id) {
    for (final k in values) {
      if (k.id == id) return k;
    }
    return null;
  }
}

/// Upper bound for every stored number; keeps JSON and arithmetic exact.
const trackerMaxValue = 10000000;
const trackerMaxItems = 20;
const trackerMaxNameLength = 60;

class TrackerItem {
  const TrackerItem({required this.label, required this.value, this.target});

  final String label;

  /// counter: count · progress: done · debt: remaining.
  final int value;

  /// counter: optional round · progress: required total · debt: initial total.
  final int? target;

  TrackerItem copyWith({String? label, int? value, int? target}) => TrackerItem(
    label: label ?? this.label,
    value: value ?? this.value,
    target: target ?? this.target,
  );

  Map<String, dynamic> toJson() => {
    'label': label,
    'value': value,
    if (target != null) 'target': target,
  };
}

/// Local calendar day key, e.g. 2026-11-22.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

final _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// What happened to a row of the kaza tracker.
enum TrackerEventKind {
  /// [TrackerEvent.amount] prayers were made up.
  done('done'),

  /// A made-up mark was taken back (correction).
  undo('undo'),

  /// The remaining debt itself changed (signed): new debt added, or the
  /// user corrected their count without making prayers up.
  debt('debt');

  const TrackerEventKind(this.id);
  final String id;

  static TrackerEventKind? byId(Object? id) {
    for (final k in values) {
      if (k.id == id) return k;
    }
    return null;
  }
}

/// One line of the kaza history.
class TrackerEvent {
  const TrackerEvent({
    required this.at,
    required this.item,
    required this.kind,
    required this.amount,
  });

  /// Local time, milliseconds since epoch.
  final int at;
  final int item;
  final TrackerEventKind kind;

  /// done/undo: positive count · debt: signed change of the remaining count.
  final int amount;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(at);

  Map<String, dynamic> toJson() => {
    'at': at,
    'item': item,
    'kind': kind.id,
    'amount': amount,
  };
}

/// The pinned kaza tracker: always present, first, never deleted.
const kazaTrackerId = 'kaza';
const kazaTrackerName = 'Kaza namazlary';

/// History kept for the kaza tracker (the detail page shows 30 days).
const trackerLogDays = 31;
const trackerMaxLog = 2000;

/// Taps on the same row within this window become one history line.
const trackerLogMerge = Duration(minutes: 10);

class Tracker {
  const Tracker({
    required this.id,
    required this.name,
    required this.kind,
    this.unit = '',
    this.step = 1,
    this.items = const [],
    this.days = const {},
    this.log = const [],
    this.createdAt = 0,
  });

  /// A fresh, empty kaza tracker (the user enters their counts).
  factory Tracker.kaza(DateTime now) => Tracker(
    id: kazaTrackerId,
    name: kazaTrackerName,
    kind: TrackerKind.debt,
    unit: 'namaz',
    items: [
      for (final p in kazaPrayers) TrackerItem(label: p, value: 0, target: 0),
    ],
    createdAt: now.millisecondsSinceEpoch,
  );

  final String id, name, unit;
  final TrackerKind kind;
  final int step, createdAt;
  final List<TrackerItem> items;

  /// Positive activity per local day (pages read, prayers made up, taps, 1
  /// for a done habit). Drives "Bu gün" and the streak.
  final Map<String, int> days;

  /// Kaza only: what was made up, taken back or added, oldest first, for
  /// the last [trackerLogDays] days.
  final List<TrackerEvent> log;

  bool get isKaza => id == kazaTrackerId;

  Tracker copyWith({
    String? id,
    String? name,
    String? unit,
    int? step,
    List<TrackerItem>? items,
    Map<String, int>? days,
    List<TrackerEvent>? log,
  }) => Tracker(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind,
    unit: unit ?? this.unit,
    step: step ?? this.step,
    items: items ?? this.items,
    days: days ?? this.days,
    log: log ?? this.log,
    createdAt: createdAt,
  );

  /// Appends to the kaza history, merging repeated taps on the same row and
  /// dropping lines older than [trackerLogDays].
  List<TrackerEvent> _history(
    int item,
    TrackerEventKind kind,
    int amount,
    DateTime now,
  ) {
    if (!isKaza || amount == 0) return log;
    final today = DateTime(now.year, now.month, now.day);
    final oldest = DateTime(
      today.year,
      today.month,
      today.day - trackerLogDays + 1,
    ).millisecondsSinceEpoch;
    final next = [
      for (final e in log)
        if (e.at >= oldest) e,
    ];
    final at = now.millisecondsSinceEpoch;
    final last = next.isEmpty ? null : next.last;
    if (last != null &&
        last.item == item &&
        last.kind == kind &&
        last.amount.sign == amount.sign &&
        dayKey(last.time) == dayKey(now) &&
        at - last.at <= trackerLogMerge.inMilliseconds &&
        at >= last.at) {
      final merged = (last.amount + amount).clamp(
        -trackerMaxValue,
        trackerMaxValue,
      );
      next[next.length - 1] = TrackerEvent(
        at: at,
        item: item,
        kind: kind,
        amount: merged,
      );
    } else {
      next.add(TrackerEvent(at: at, item: item, kind: kind, amount: amount));
    }
    while (next.length > trackerMaxLog) {
      next.removeAt(0);
    }
    return List.unmodifiable(next);
  }

  /// Sum of [days] over the [count] local days ending with [now].
  int lastDays(DateTime now, int count) {
    var sum = 0;
    for (var i = 0; i < count; i++) {
      sum += days[dayKey(DateTime(now.year, now.month, now.day - i))] ?? 0;
    }
    return sum;
  }

  int today(DateTime now) => days[dayKey(now)] ?? 0;

  int get total => items.fold(0, (a, i) => a + i.value);
  int get totalTarget => items.fold(0, (a, i) => a + (i.target ?? 0));

  /// 0..1, or null when there is no meaningful target.
  double? get fraction {
    switch (kind) {
      case TrackerKind.progress:
        final t = totalTarget;
        return t <= 0 ? null : (total / t).clamp(0.0, 1.0);
      case TrackerKind.debt:
        final t = totalTarget;
        return t <= 0 ? null : ((t - total) / t).clamp(0.0, 1.0);
      case TrackerKind.counter:
        final t = items.isEmpty ? null : items.first.target;
        if (t == null || t <= 0) return null;
        final v = items.first.value;
        // A completed round shows full until the next tap starts a new one.
        return v == 0 ? 0 : ((v - 1) % t + 1) / t;
      case TrackerKind.habit:
        return null;
    }
  }

  /// Consecutive active days ending today, or yesterday while today is open.
  int streak(DateTime now) {
    var day = DateTime(now.year, now.month, now.day);
    if ((days[dayKey(day)] ?? 0) <= 0) {
      day = day.subtract(const Duration(days: 1));
    }
    var n = 0;
    while ((days[dayKey(day)] ?? 0) > 0) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }

  Map<String, int> _logged(int amount, DateTime now) {
    final key = dayKey(now);
    final next = Map<String, int>.of(days);
    final value = ((next[key] ?? 0) + amount).clamp(0, trackerMaxValue);
    if (value == 0) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    return next;
  }

  /// Records [amount] units of activity on [item]. Negative amounts correct
  /// mistakes. Values never leave their valid range.
  Tracker record(int item, int amount, DateTime now) {
    if (kind == TrackerKind.habit || item < 0 || item >= items.length) {
      return this;
    }
    final current = items[item];
    final int next;
    switch (kind) {
      case TrackerKind.counter:
        next = (current.value + amount).clamp(0, trackerMaxValue);
      case TrackerKind.progress:
        next = (current.value + amount).clamp(0, current.target ?? 0);
      case TrackerKind.debt:
        // A correction only gives back what was made up; new debt goes
        // through [adjustDebt].
        next = (current.value - amount).clamp(
          0,
          math.max(current.value, current.target ?? 0),
        );
      case TrackerKind.habit:
        return this;
    }
    final applied = kind == TrackerKind.debt
        ? current.value - next
        : next - current.value;
    if (applied == 0) return this;
    return copyWith(
      items: [
        for (var i = 0; i < items.length; i++)
          i == item ? current.copyWith(value: next) : items[i],
      ],
      days: _logged(applied, now),
      log: kind == TrackerKind.debt
          ? _history(
              item,
              applied > 0 ? TrackerEventKind.done : TrackerEventKind.undo,
              applied.abs(),
              now,
            )
          : log,
    );
  }

  /// Debt only: changes [item]'s remaining count by [delta] without counting
  /// it as made up (new debt, or the user's own correction). The initial
  /// total moves with it, so the made-up count and progress stay true.
  Tracker adjustDebt(int item, int delta, DateTime now) {
    if (kind != TrackerKind.debt || item < 0 || item >= items.length) {
      return this;
    }
    final current = items[item];
    final value = (current.value + delta).clamp(0, trackerMaxValue);
    final applied = value - current.value;
    if (applied == 0) return this;
    final target = ((current.target ?? current.value) + applied).clamp(
      value,
      trackerMaxValue,
    );
    return copyWith(
      items: [
        for (var i = 0; i < items.length; i++)
          i == item
              ? TrackerItem(label: current.label, value: value, target: target)
              : items[i],
      ],
      log: _history(item, TrackerEventKind.debt, applied, now),
    );
  }

  /// Debt only: sets every row's remaining count (editor), see [adjustDebt].
  Tracker withRemaining(List<int> values, DateTime now) {
    var t = this;
    for (var i = 0; i < values.length && i < items.length; i++) {
      t = t.adjustDebt(i, values[i] - t.items[i].value, now);
    }
    return t;
  }

  /// Habit only: marks or unmarks [now]'s day.
  Tracker toggleDay(DateTime now) {
    if (kind != TrackerKind.habit) return this;
    final key = dayKey(now);
    final next = Map<String, int>.of(days);
    if (next.remove(key) == null) next[key] = 1;
    return copyWith(days: next);
  }

  /// Counter only: starts a new round; the day log is kept.
  Tracker resetCount() => kind != TrackerKind.counter || items.isEmpty
      ? this
      : copyWith(items: [items.first.copyWith(value: 0)]);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.id,
    'unit': unit,
    'step': step,
    'createdAt': createdAt,
    'items': [for (final i in items) i.toJson()],
    'days': days,
    'log': [for (final e in log) e.toJson()],
  };

  /// Null when this tracker is not internally consistent.
  static String? problem(Tracker t) {
    bool okInt(int? v) => v == null || (v >= 0 && v <= trackerMaxValue);
    if (t.id.isEmpty || t.id.length > 64) return 'id';
    if (t.name.trim().isEmpty || t.name.length > trackerMaxNameLength) {
      return 'name';
    }
    if (t.unit.length > 30) return 'unit';
    if (t.step < 1 || t.step > trackerMaxValue) return 'step';
    if (t.items.length > trackerMaxItems) return 'items';
    for (final i in t.items) {
      if (i.label.length > trackerMaxNameLength) return 'item label';
      if (!okInt(i.value) || !okInt(i.target)) return 'item value';
    }
    switch (t.kind) {
      case TrackerKind.counter:
        if (t.items.length != 1) return 'counter items';
        final target = t.items.first.target;
        if (target != null && target < 1) return 'counter target';
      case TrackerKind.progress:
        if (t.items.length != 1) return 'progress items';
        final i = t.items.first;
        if (i.target == null || i.target! < 1 || i.value > i.target!) {
          return 'progress target';
        }
      case TrackerKind.debt:
        if (t.items.isEmpty) return 'debt items';
        for (final i in t.items) {
          if (i.label.trim().isEmpty) return 'debt label';
          if (i.target == null || i.value > i.target!) return 'debt target';
        }
      case TrackerKind.habit:
        if (t.items.isNotEmpty) return 'habit items';
    }
    for (final e in t.days.entries) {
      if (!_dayPattern.hasMatch(e.key) || e.value < 1 || !okInt(e.value)) {
        return 'days';
      }
    }
    if (t.isKaza &&
        (t.kind != TrackerKind.debt ||
            t.items.length != kazaPrayers.length ||
            [
              for (var i = 0; i < kazaPrayers.length; i++)
                t.items[i].label == kazaPrayers[i],
            ].contains(false))) {
      return 'kaza';
    }
    if (t.log.isNotEmpty && !t.isKaza) return 'log';
    if (t.log.length > trackerMaxLog) return 'log';
    for (final e in t.log) {
      final ok = switch (e.kind) {
        TrackerEventKind.done ||
        TrackerEventKind.undo => okInt(e.amount) && e.amount > 0,
        TrackerEventKind.debt => e.amount != 0 && okInt(e.amount.abs()),
      };
      if (!ok || e.at < 0 || e.item < 0 || e.item >= t.items.length) {
        return 'log';
      }
    }
    return null;
  }

  static Map<String, int> _days(Map<dynamic, dynamic> raw) {
    final days = <String, int>{};
    for (final e in raw.entries) {
      if (e.key is! String || e.value is! int) {
        throw const FormatException('day');
      }
      days[e.key as String] = e.value as int;
    }
    return days;
  }

  static List<TrackerEvent> _log(Object? raw) {
    if (raw == null) return const [];
    if (raw is! List) throw const FormatException('log');
    return [
      for (final e in raw)
        if (e is Map &&
            e['at'] is int &&
            e['item'] is int &&
            e['amount'] is int &&
            TrackerEventKind.byId(e['kind']) != null)
          TrackerEvent(
            at: e['at'] as int,
            item: e['item'] as int,
            kind: TrackerEventKind.byId(e['kind'])!,
            amount: e['amount'] as int,
          )
        else
          throw const FormatException('log entry'),
    ];
  }

  static Tracker fromJson(Object? json, {int version = trackerSchemaVersion}) {
    if (json is! Map) throw const FormatException('tracker');
    T field<T>(String key) {
      final v = json[key];
      if (v is! T) throw FormatException(key);
      return v;
    }

    final kind = TrackerKind.byId(json['kind']);
    if (kind == null) throw const FormatException('kind');
    final rawItems = field<List<dynamic>>('items');
    final rawDays = field<Map<dynamic, dynamic>>('days');
    final tracker = Tracker(
      id: field<String>('id'),
      name: field<String>('name'),
      kind: kind,
      unit: field<String>('unit'),
      step: field<int>('step'),
      createdAt: field<int>('createdAt'),
      items: [
        for (final raw in rawItems)
          if (raw is Map &&
              raw['label'] is String &&
              raw['value'] is int &&
              (raw['target'] == null || raw['target'] is int))
            TrackerItem(
              label: raw['label'] as String,
              value: raw['value'] as int,
              target: raw['target'] as int?,
            )
          else
            throw const FormatException('item'),
      ],
      days: _days(rawDays),
      // Version 1 had no history; version 2 always writes it.
      log: version == 1
          ? (json.containsKey('log')
                ? throw const FormatException('log')
                : const [])
          : _log(json['log'] ?? (throw const FormatException('log'))),
    );
    final issue = problem(tracker);
    if (issue != null) throw FormatException(issue);
    return tracker;
  }
}

/// 2: kaza history (`log`). Version 1 data is read as having none.
const trackerSchemaVersion = 2;
const trackerFormat = 'kuran-kitaphanasy-hasaplar';

Map<String, dynamic> encodeTrackers(List<Tracker> trackers) => {
  'format': trackerFormat,
  'version': trackerSchemaVersion,
  'trackers': [for (final t in trackers) t.toJson()],
};

/// Strict inverse of [encodeTrackers]; throws [FormatException] otherwise.
List<Tracker> decodeTrackers(Object? json) {
  if (json is! Map ||
      json['format'] != trackerFormat ||
      (json['version'] != 1 && json['version'] != trackerSchemaVersion) ||
      json['trackers'] is! List) {
    throw const FormatException('envelope');
  }
  final version = json['version'] as int;
  final list = [
    for (final t in json['trackers'] as List)
      Tracker.fromJson(t, version: version),
  ];
  if (list.map((t) => t.id).toSet().length != list.length) {
    throw const FormatException('duplicate id');
  }
  return list;
}

/// Prayer rows for a kaza namaz tracker (Hanafi: witr is made up too).
const kazaPrayers = ['Ertir', 'Öýle', 'Ikindi', 'Agşam', 'Ýassy', 'Witr'];

/// A debt tracker from the old kaza template (perhaps with rows removed):
/// every row is a distinct prayer name, and it is named kaza unless it kept
/// all six rows. Anything else could lose data and is left alone.
bool _adoptable(Tracker t) {
  if (t.kind != TrackerKind.debt || t.items.isEmpty) return false;
  final labels = [for (final i in t.items) i.label.trim()];
  if (!labels.every(kazaPrayers.contains)) return false;
  if (labels.toSet().length != labels.length) return false;
  return labels.length == kazaPrayers.length ||
      t.name.toLowerCase().contains('kaza');
}

/// Puts the pinned kaza tracker first, adopting a kaza tracker made from the
/// old template (same six rows) or adding an empty one.
List<Tracker> withKazaFirst(List<Tracker> list, DateTime now) {
  var kaza = list.where((t) => t.isKaza).firstOrNull;
  var rest = [
    for (final t in list)
      if (!t.isKaza) t,
  ];
  if (kaza == null) {
    final legacy = rest.indexWhere(_adoptable);
    if (legacy >= 0) {
      final old = rest.removeAt(legacy);
      // Rows are matched by prayer name; prayers the old one lacked start
      // empty.
      kaza = Tracker.kaza(now).copyWith(
        items: [
          for (final p in kazaPrayers)
            old.items.where((i) => i.label.trim() == p).firstOrNull ??
                TrackerItem(label: p, value: 0, target: 0),
        ],
        days: old.days,
      );
    }
  }
  return [kaza ?? Tracker.kaza(now), ...rest];
}

/// Ready-made starting points; every field stays editable.
class TrackerTemplate {
  const TrackerTemplate({
    required this.key,
    required this.title,
    required this.description,
    required this.kind,
    required this.name,
    this.unit = '',
    this.step = 1,
    this.target,
    this.labels = const [],
  });

  final String key, title, description, name, unit;
  final TrackerKind kind;
  final int step;
  final int? target;
  final List<String> labels;
}

const trackerTemplates = [
  TrackerTemplate(
    key: 'book',
    title: 'Kitap okamak',
    description: 'Okan sahypalaryňyz we kitabyň tamamlanyşy.',
    kind: TrackerKind.progress,
    name: 'Kitap okamak',
    unit: 'sahypa',
    step: 10,
    target: 300,
  ),
  TrackerTemplate(
    key: 'hatym',
    title: 'Hatym',
    description: 'Kurany Kerimi 604 sahypa boýunça tamamlamak.',
    kind: TrackerKind.progress,
    name: 'Hatym',
    unit: 'sahypa',
    step: 20,
    target: 604,
  ),
  TrackerTemplate(
    key: 'habit',
    title: 'Gündelik endik',
    description: 'Oraza, sadaka ýaly her gün belleýän işiňiz.',
    kind: TrackerKind.habit,
    name: 'Gündelik endik',
  ),
];
