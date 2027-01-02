import 'package:intl/intl.dart';

import '../l10n/tr.dart';
import 'models.dart';
import 'species.dart';

/// 명예의 전당: 이룬 가훈 한 장.
class DoneGoal {
  DoneGoal({
    required this.index,
    required this.goal,
    required this.day,
    this.since,
    this.minutes,
    this.days,
    this.top,
    this.pets = const [],
    this.note,
  });

  /// goalsDone 안의 순서.
  final int index;
  final String goal;

  /// 이룬 날·건 날('yyyy-MM-dd'). 예전 저장본은 건 날이 없을 수 있다.
  final String day;
  final String? since;
  final int? minutes, days;

  /// 가장 많이 한 활동 이름(학습·운동…).
  final String? top;
  final List<PetMark> pets;
  final String? note;

  /// 건 날부터 이룬 날까지(둘 다 포함) 며칠.
  int? get span => since == null ? null : daysBetween(DateTime.parse(since!), DateTime.parse(day)) + 1;

  factory DoneGoal.fromMap(int i, Map<String, String> m) => DoneGoal(
        index: i,
        goal: m['goal'] ?? '',
        day: m['day'] ?? '',
        since: m['since'],
        minutes: int.tryParse(m['minutes'] ?? ''),
        days: int.tryParse(m['days'] ?? ''),
        top: _topLabel(m['top']),
        pets: PetMark.parseList(m['pets']),
        note: m['note'],
      );
}

/// 활동 이름은 지금 언어로 보여 준다. 예전 저장본에는 그때 언어의 이름이 그대로 적혀 있다.
String? _topLabel(String? v) =>
    TaskCategory.values.where((c) => c.name == v || c.koLabel == v || trDicts.values.any((d) => d['cat::${c.koLabel}'] == v)).firstOrNull?.label ?? v;

/// 그때 함께한 펫(종·이름·단계).
class PetMark {
  const PetMark(this.species, this.name, this.stage);
  final Species species;
  final String name;
  final int stage;

  String encode() => '${species.name}~${name.replaceAll('~', '').replaceAll('|', '')}~$stage';

  static List<PetMark> parseList(String? s) {
    if (s == null || s.isEmpty) return const [];
    return [
      for (final p in s.split('|'))
        if (p.split('~') case [final sp, final name, final st]) PetMark(Species.fromName(sp), name, int.tryParse(st) ?? 0),
    ];
  }

  static String encodeList(List<PetMark> l) => l.map((p) => p.encode()).join('|');
}

/// 예전(12-17 잠깐) 벽에 걸었던 이룬 가훈 액자 값. 불러올 때 내린다.
int? doneIndexOf(String wallValue) =>
    wallValue.startsWith('done#') ? int.tryParse(wallValue.substring(5)) : null;

/// 'yyyy-MM-dd' → 한국어 'yyyy.MM.dd', 영어 'Dec 29, 2026'.
String dotDate(String key) {
  final d = appLang == AppLang.ko ? null : DateTime.tryParse(key);
  return d == null ? key.replaceAll('-', '.') : DateFormat.yMMMd(appLang.name).format(d);
}
