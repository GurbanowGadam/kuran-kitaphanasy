/// Tesbih: a dhikr counter with rounds. Pure state, no Flutter.
library;

class Dhikr {
  const Dhikr(this.id, this.name, [this.arabic]);
  final String id;

  /// Türkmen reading of the phrase.
  final String name;

  /// The phrase in Arabic; null for the free counter.
  final String? arabic;
}

/// Offered phrases, in the usual order after the prayer.
const dhikrs = [
  Dhikr('subhanalla', 'Subhanalla', 'سُبْحَانَ اللّٰهِ'),
  Dhikr('elhamdulilla', 'Elhamdulilla', 'اَلْحَمْدُ لِلّٰهِ'),
  Dhikr('allahu-ekber', 'Allahu ekber', 'اَللّٰهُ أَكْبَرُ'),
  Dhikr('la-ilaha', 'La ilaha illalla', 'لَا إِلٰهَ إِلَّا اللّٰهُ'),
  Dhikr('estagfirulla', 'Estagfirulla', 'أَسْتَغْفِرُ اللّٰهَ'),
  Dhikr('salawat', 'Salawat', 'اَللّٰهُمَّ صَلِّ عَلٰى مُحَمَّدٍ'),
  Dhikr('erkin', 'Erkin sanaw'),
];

/// Round lengths offered; 0 means no target (count on and on).
const tesbihTargets = [33, 99, 100, 0];

class DhikrCount {
  const DhikrCount([this.count = 0, this.rounds = 0]);
  final int count, rounds;
}

typedef TapResult = ({TesbihState state, bool roundDone});

String _day(DateTime t) => '${t.year}-${t.month}-${t.day}';

class TesbihState {
  const TesbihState({
    this.dhikr = 'subhanalla',
    this.target = 33,
    this.counts = const {},
    this.day = '',
    this.todayCount = 0,
    this.total = 0,
    this.haptics = true,
  });

  final String dhikr;
  final int target;
  final Map<String, DhikrCount> counts;

  /// Local date of [todayCount].
  final String day;
  final int todayCount, total;

  /// Vibrate on each bead and more strongly at the end of a round.
  final bool haptics;

  Dhikr get phrase => dhikrs.firstWhere((d) => d.id == dhikr);
  DhikrCount get current => counts[dhikr] ?? const DhikrCount();

  int today(DateTime now) => day == _day(now) ? todayCount : 0;

  TesbihState _copy({
    String? dhikr,
    int? target,
    Map<String, DhikrCount>? counts,
    String? day,
    int? todayCount,
    int? total,
    bool? haptics,
  }) => TesbihState(
    dhikr: dhikr ?? this.dhikr,
    target: target ?? this.target,
    counts: counts ?? this.counts,
    day: day ?? this.day,
    todayCount: todayCount ?? this.todayCount,
    total: total ?? this.total,
    haptics: haptics ?? this.haptics,
  );

  TesbihState _withCurrent(DhikrCount c) =>
      _copy(counts: {...counts, dhikr: c});

  TapResult tap(DateTime now) {
    final c = current;
    final done = target > 0 && c.count + 1 >= target;
    return (
      state: _withCurrent(
        done ? DhikrCount(0, c.rounds + 1) : DhikrCount(c.count + 1, c.rounds),
      )._copy(day: _day(now), todayCount: today(now) + 1, total: total + 1),
      roundDone: done,
    );
  }

  /// One bead back; steps into the previous round when at its start.
  TesbihState undo(DateTime now) {
    final c = current;
    final DhikrCount back;
    if (c.count > 0) {
      back = DhikrCount(c.count - 1, c.rounds);
    } else if (c.rounds > 0 && target > 0) {
      back = DhikrCount(target - 1, c.rounds - 1);
    } else {
      return this;
    }
    final t = today(now);
    return _withCurrent(back)._copy(
      day: _day(now),
      todayCount: t > 0 ? t - 1 : 0,
      total: total > 0 ? total - 1 : 0,
    );
  }

  /// Clears the current dhikr's count and rounds; totals are history.
  TesbihState reset() => _withCurrent(const DhikrCount());

  TesbihState select(String id) =>
      dhikrs.any((d) => d.id == id) ? _copy(dhikr: id) : this;

  TesbihState withTarget(int value) =>
      tesbihTargets.contains(value) ? _copy(target: value) : this;

  TesbihState withHaptics(bool value) => _copy(haptics: value);

  Map<String, dynamic> toJson() => {
    'version': 1,
    'dhikr': dhikr,
    'target': target,
    'counts': {
      for (final e in counts.entries) e.key: [e.value.count, e.value.rounds],
    },
    'day': day,
    'today': todayCount,
    'total': total,
    'haptics': haptics,
  };

  /// Unknown or damaged values fall back one by one; nothing is invented.
  factory TesbihState.fromJson(Object? json) {
    if (json is! Map || json['version'] != 1) return const TesbihState();
    int nat(Object? v) => v is int && v >= 0 ? v : 0;
    final counts = <String, DhikrCount>{};
    final raw = json['counts'];
    if (raw is Map) {
      for (final d in dhikrs) {
        final v = raw[d.id];
        if (v is List && v.length == 2) {
          counts[d.id] = DhikrCount(nat(v[0]), nat(v[1]));
        }
      }
    }
    final dhikr = json['dhikr'];
    final target = json['target'];
    return TesbihState(
      dhikr: dhikrs.any((d) => d.id == dhikr) ? dhikr as String : 'subhanalla',
      target: tesbihTargets.contains(target) ? target as int : 33,
      counts: counts,
      day: json['day'] is String ? json['day'] as String : '',
      todayCount: nat(json['today']),
      total: nat(json['total']),
      haptics: json['haptics'] is bool ? json['haptics'] as bool : true,
    );
  }
}
