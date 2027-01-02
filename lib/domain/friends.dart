// 친구 기능(12-21 사용자 결정: 첫 출시부터 넣되 범위를 좁힌다).
// 친구 코드로 추가·삭제·차단, 친구 집 구경, 친구가 지금 하는 일(기본은 분류만).
// 방명록·좋아요·놀러 가기처럼 글이나 주고받기가 생기는 건 업데이트로 미룬다.

import '../l10n/tr.dart';
import 'friend_words.dart';
import 'house.dart';
import 'models.dart';
import 'species.dart';

/// 친구에게 보이는 내 집 한 장(서버에 올리는 내용 전부). 할 일 이름은 [title]에만 들어가고,
/// 공개 설정을 켠 사람만 채운다.
class HouseCard {
  HouseCard({
    required this.name,
    required this.species,
    required this.stage,
    this.motto,
    this.house = const [],
    this.rooms = const {startRoomId},
    this.roomThemes = const {},
    this.roomFloors = const {},
    this.wall = const {},
    this.activity,
    this.title,
    this.since,
    this.todayMinutes = 0,
    this.streak = 0,
    this.updated,
    this.day,
    this.parts = const [],
    this.goal,
  });

  /// 오늘 시계가 어느 날 것인지(새벽 4시 기준 날짜 키). 보는 사람의 오늘과 다르면 시계를 비워 보인다.
  final String? day;

  /// 오늘 끝낸 기록 조각(시각 0~24, 분류). 할 일 이름은 넣지 않는다. 기록 중인 조각은 [since]로 그린다.
  final List<(double, double, TaskCategory)> parts;

  /// 오늘 목표 대비 비율(0~1).
  final double? goal;

  /// 펫 이름(없으면 종 이름).
  final String name;
  final Species species;
  final int stage;

  /// 다짐(액자 글). 공개 설정을 끄면 비운다.
  final String? motto;
  final List<HousePlacement> house;
  final Set<int> rooms;
  final Map<int, String> roomThemes, roomFloors;
  final Map<String, String> wall;

  /// 지금 기록 중인 할 일의 분류(없으면 쉬는 중).
  final TaskCategory? activity;

  /// 지금 하는 할 일 이름(공개 설정을 켰을 때만).
  final String? title;

  /// 지금 기록을 시작한 시각.
  final DateTime? since;

  /// 오늘 기록한 분, 연속 출석.
  final int todayMinutes, streak;

  /// 서버에 올린 시각.
  final DateTime? updated;

  Map<String, dynamic> toJson() => {
        'n': name,
        'sp': species.name,
        'st': stage,
        if (motto != null) 'm': motto,
        'h': house.map((p) => p.toJson()).toList(),
        'r': rooms.toList()..sort(),
        if (roomThemes.isNotEmpty) 'rt': {for (final e in roomThemes.entries) '${e.key}': e.value},
        if (roomFloors.isNotEmpty) 'rf': {for (final e in roomFloors.entries) '${e.key}': e.value},
        if (wall.isNotEmpty) 'w': wall,
        if (activity != null) 'a': activity!.name,
        if (title != null) 't': title,
        if (since != null) 's': since!.toUtc().toIso8601String(),
        'tm': todayMinutes,
        'sk': streak,
        if (updated != null) 'u': updated!.toUtc().toIso8601String(),
        if (day != null) 'd': day,
        if (parts.isNotEmpty) 'p': [for (final (a, b, k) in parts) [_r(a), _r(b), k.name]],
        if (goal != null) 'g': _r(goal!),
      };

  static double _r(double v) => (v * 100).round() / 100;

  /// 친구가 아직 아닌 사람에게 보일 만큼만(이름·펫).
  HouseCard get faceOnly => HouseCard(name: name, species: species, stage: stage);

  /// 친구에게 보일 글: 줄바꿈을 없애고 [max]글자에서 자르고, 거친 말은 가린다.
  static String _text(Object? v, int max) {
    final s = '${v ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
    final chars = s.runes.toList();
    return softenWords(chars.length > max ? '${String.fromCharCodes(chars.take(max))}…' : s);
  }

  /// 서버에서 받은 카드. 내 앱에 아직 없는 가구는 빼고 보여 준다(친구가 새 판을 먼저 받았을 때).
  /// 남이 올린 내용이라 믿지 않는다: 이상한 값은 버리거나 범위 안으로 맞추고, 긴 글은 자른다.
  static HouseCard fromJson(Map<String, dynamic> j) {
    Map<int, String> intMap(Object? m) =>
        {for (final e in (m is Map ? m : const {}).entries) int.tryParse('${e.key}') ?? -1: '${e.value}'}..remove(-1);
    List list(String k) => j[k] is List ? j[k] as List : const [];
    int count(String k) => j[k] is num ? (j[k] as num).toInt().clamp(0, 100000) : 0;
    DateTime? time(String k) => j[k] is String ? DateTime.tryParse(j[k] as String)?.toLocal() : null;
    HousePlacement? piece(Object? p) {
      try {
        return HousePlacement.fromJson((p as Map).cast<String, dynamic>());
      } catch (_) {
        return null;
      }
    }

    final species = Species.fromName('${j['sp'] ?? 'sprout'}');
    final motto = _text(j['m'], 40), title = _text(j['t'], 24);
    return HouseCard(
      name: _text(j['n'], 16),
      species: species,
      stage: count('st').clamp(0, species.lastStage),
      motto: motto.isEmpty ? null : motto,
      house: [for (final p in list('h').take(300)) ?piece(p)],
      rooms: {startRoomId, for (final r in list('r')) if (r is num && houseRooms.any((x) => x.id == r.toInt())) r.toInt()},
      roomThemes: intMap(j['rt']),
      roomFloors: intMap(j['rf']),
      wall: {
        for (final e in (j['w'] is Map ? j['w'] as Map : const {}).entries.take(200)) '${e.key}': '${e.value}',
      },
      activity: j['a'] == null ? null : TaskCategory.fromName('${j['a']}'),
      title: title.isEmpty ? null : title,
      since: time('s'),
      todayMinutes: count('tm').clamp(0, 24 * 60),
      streak: count('sk'),
      updated: time('u'),
      day: j['d'] is String ? j['d'] as String : null,
      parts: [
        for (final p in list('p').take(200))
          if (p case [num a, num b, Object k] when a >= 0 && b <= 24 && a < b)
            (a.toDouble(), b.toDouble(), TaskCategory.fromName('$k')),
      ],
      goal: j['g'] is num ? (j['g'] as num).toDouble().clamp(0.0, 1.0) : null,
    );
  }

  /// 기록 중이라도 오래 소식이 없으면(앱을 끈 채 잊었을 수 있다) 쉬는 중으로 본다.
  static const staleAfter = Duration(hours: 6);

  /// 지금 기록 중인가([now] 기준).
  /// 친구 휴대폰 시계가 조금 빠른 것은 봐주되, 한참 뒤 시각이면 믿지 않는다.
  bool busyAt(DateTime now) {
    if (activity == null || since == null) return false;
    final d = now.difference(since!);
    return d < staleAfter && d > const Duration(minutes: -5);
  }

  /// 카드를 올린 지 며칠째인가(새벽 4시 기준). 친구가 앱을 안 열면 카드는 마지막 모습 그대로라,
  /// 어제 올린 '오늘 기록'을 오늘 것으로 보이지 않게 한다.
  int daysOldAt(DateTime now) => updated == null
      ? 0
      : daysBetween(DateTime.parse(logicalDayKey(updated!)), DateTime.parse(logicalDayKey(now)));

  /// 오늘 기록한 분(오늘 올린 카드일 때만).
  int todayMinutesAt(DateTime now) => daysOldAt(now) > 0 ? 0 : todayMinutes;

  /// 연속 출석. 이틀 넘게 소식이 없으면 끊겼을 수 있어 보이지 않는다.
  int streakAt(DateTime now) => daysOldAt(now) > 1 ? 0 : streak;

  /// 친구 목록에 보일 한 줄: "학습 중 · 32분째" / "쉬는 중 · 오늘 1시간 10분".
  String statusLine(DateTime now) {
    if (busyAt(now)) {
      final m = now.difference(since!).inMinutes.clamp(0, 24 * 60);
      final what = title ?? activity!.label;
      return tr('{p0} 중 · {p1}째', {'p0': what, 'p1': _hm(m)});
    }
    final done = todayMinutesAt(now);
    return done > 0 ? tr('쉬는 중 · 오늘 {p0}', {'p0': _hm(done)}) : tr('쉬는 중');
  }

  static String _hm(int m) => m < 60 ? tr('{p0}분', {'p0': m}) : (m % 60 == 0 ? tr('{p0}시간', {'p0': m ~/ 60}) : tr('{p0}시간 {p1}분', {'p0': m ~/ 60, 'p1': m % 60}));
}

/// 친구 사이 상태.
enum FriendLink {
  /// 서로 친구.
  friend,

  /// 상대가 나에게 보낸 요청(수락 대기).
  incoming,

  /// 내가 보낸 요청(상대 수락 대기).
  outgoing,
}

/// 친구 목록 한 줄.
class FriendEntry {
  FriendEntry({required this.uid, required this.link, this.card, this.code});
  final String uid;
  final FriendLink link;

  /// 친구 집 카드(서로 친구일 때만 받는다. 요청 중엔 이름·펫만).
  final HouseCard? card;
  final String? code;
}

/// 친구 코드: 헷갈리는 글자(0·O·1·I·L)를 뺀 6글자.
const friendCodeChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const friendCodeLength = 6;

/// 사용자가 친 코드를 맞춘다(소문자·띄어쓰기·하이픈 허용). 모양이 틀리면 null.
String? normalizeFriendCode(String raw) {
  final s = raw.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
  if (s.length != friendCodeLength) return null;
  for (final ch in s.split('')) {
    if (!friendCodeChars.contains(ch)) return null;
  }
  return s;
}

/// 보기 좋게 세 글자씩: "K7M-2QX".
String prettyFriendCode(String code) =>
    code.length == friendCodeLength ? '${code.substring(0, 3)}-${code.substring(3)}' : code;
