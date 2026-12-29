import '../l10n/tr.dart';
// 친구 서버 연결부. 실제 서버(Firebase)는 계정이 준비되면 붙이고, 그전엔 [FakeFriendService]가
// 같은 약속으로 돌아간다(시험·체험판). 화면은 [FriendService]만 안다.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/friends.dart';
import '../domain/house.dart';
import '../domain/models.dart';
import '../domain/species.dart';

/// 코드로 친구 요청한 결과.
enum FriendAddResult {
  /// 요청을 보냈다(상대가 수락하면 친구).
  sent,

  /// 상대도 나에게 요청해 둔 상태라 바로 친구가 됐다.
  friends,

  /// 내 코드.
  self,

  /// 코드 모양이 틀렸다.
  badCode,

  /// 그런 코드가 없다.
  notFound,

  /// 이미 친구이거나 요청 중.
  already,

  /// 내가 차단했거나 상대가 나를 차단했다(누가 막았는지는 알려 주지 않는다).
  unavailable,

  /// 연결 실패.
  error,
}

/// 친구 기능이 쓰는 서버 약속. 바뀌면 [notifyListeners]로 화면을 다시 그린다.
abstract class FriendService extends ChangeNotifier {
  /// 로그인·코드 받기가 끝났나.
  bool get ready;

  /// 실제 서버가 아니라 체험용 친구인가(화면에 '체험용'이라고 알린다).
  bool get demo;

  /// 내 친구 코드(준비 전엔 null).
  String? get myCode;

  /// 친구·받은 요청·보낸 요청.
  List<FriendEntry> get entries;

  List<FriendEntry> get friends => [for (final e in entries) if (e.link == FriendLink.friend) e];
  List<FriendEntry> get incoming => [for (final e in entries) if (e.link == FriendLink.incoming) e];
  List<FriendEntry> get outgoing => [for (final e in entries) if (e.link == FriendLink.outgoing) e];

  /// 로그인하고 내 코드를 받고 친구 목록을 듣기 시작한다.
  Future<void> start();

  /// 내 집 카드를 올린다(친구에게만 보인다).
  Future<void> publish(HouseCard card);

  Future<FriendAddResult> request(String rawCode);
  Future<void> accept(String uid);
  Future<void> decline(String uid);
  Future<void> remove(String uid);

  /// 차단: 친구·요청을 모두 끊고, 그 사람은 다시 요청할 수 없다(상대에겐 알리지 않는다).
  Future<void> block(String uid);

  /// 신고: 관리자에게 그 사람과 까닭을 보내고 차단한다. 상대에겐 알리지 않는다.
  Future<void> report(String uid, FriendReport why);

  /// 계정과 올린 카드·친구 관계를 모두 지우고 연결을 끊는다. 다시 [start]하면 새 코드로 시작한다.
  Future<void> deleteAccount();
}

/// 신고 까닭.
enum FriendReport { name, bully, spam, other }

// ---------------------------------------------------------------------------
// 체험·시험용: 기기 안의 가짜 서버.

/// 기기 안 가짜 서버. 시험에선 여러 [FakeFriendService]가 하나를 나눠 쓴다.
class FakeFriendHub {
  final _rand = math.Random(7);
  final cards = <String, HouseCard>{};
  final codes = <String, String>{}; // 코드 → uid
  final links = <String, Map<String, FriendLink>>{}; // uid → (상대 uid → 관계)
  final blocks = <String, Set<String>>{};
  final reports = <(String, String, FriendReport)>[]; // (신고한 사람, 상대, 까닭)
  final _listeners = <VoidCallback>{};

  /// 요청을 받으면 잠시 뒤 스스로 수락하는 체험용 친구.
  final bots = <String>{};

  String newCode() {
    while (true) {
      final c = List.generate(friendCodeLength, (_) => friendCodeChars[_rand.nextInt(friendCodeChars.length)]).join();
      if (!codes.containsKey(c)) return c;
    }
  }

  String register(String uid) {
    for (final e in codes.entries) {
      if (e.value == uid) return e.key;
    }
    final c = newCode();
    codes[c] = uid;
    return c;
  }

  void _set(String a, String b, FriendLink? l) {
    final m = links.putIfAbsent(a, () => {});
    if (l == null) {
      m.remove(b);
    } else {
      m[b] = l;
    }
  }

  void changed() {
    for (final l in [..._listeners]) {
      l();
    }
  }

  FriendAddResult request(String me, String code) {
    final to = codes[code];
    if (to == null) return FriendAddResult.notFound;
    if (to == me) return FriendAddResult.self;
    if ((blocks[me] ?? {}).contains(to) || (blocks[to] ?? {}).contains(me)) return FriendAddResult.unavailable;
    final mine = links[me]?[to];
    if (mine == FriendLink.friend || mine == FriendLink.outgoing) return FriendAddResult.already;
    if (mine == FriendLink.incoming) {
      accept(me, to);
      return FriendAddResult.friends;
    }
    _set(me, to, FriendLink.outgoing);
    _set(to, me, FriendLink.incoming);
    changed();
    if (bots.contains(to)) {
      Timer(const Duration(milliseconds: 1500), () => accept(to, me));
    }
    return FriendAddResult.sent;
  }

  void accept(String me, String from) {
    if (links[me]?[from] != FriendLink.incoming) return;
    _set(me, from, FriendLink.friend);
    _set(from, me, FriendLink.friend);
    changed();
  }

  void cut(String me, String other) {
    _set(me, other, null);
    _set(other, me, null);
    changed();
  }

  void block(String me, String other) {
    blocks.putIfAbsent(me, () => {}).add(other);
    cut(me, other);
  }

  void delete(String me) {
    for (final o in [...?links[me]?.keys]) {
      _set(o, me, null);
    }
    links.remove(me);
    cards.remove(me);
    codes.removeWhere((_, v) => v == me);
    blocks.remove(me);
    changed();
  }

  /// 체험용 친구 둘(실제 서버가 붙기 전 화면을 시험해 볼 수 있게).
  void seedDemo(DateTime now) {
    if (bots.isNotEmpty) return;
    HouseCard bot(String name, Species sp, int st, TaskCategory? a, int sinceMin, int today, List<HousePlacement> h, Set<int> rooms,
            {String? motto, List<(double, double, TaskCategory)> parts = const []}) =>
        HouseCard(
          name: name,
          species: sp,
          stage: st,
          motto: motto,
          house: h,
          rooms: rooms,
          activity: a,
          since: a == null ? null : now.subtract(Duration(minutes: sinceMin)),
          todayMinutes: today,
          streak: 5,
          updated: now,
          day: logicalDayKey(now),
          parts: parts,
          goal: (today / 120).clamp(0.0, 1.0),
        );
    final a = bot(tr('토리'), Species.shihtzu, 4, TaskCategory.study, 32, 95, [
      HousePlacement(itemId: 'desk_wood', x: 21, y: 17),
      HousePlacement(itemId: 'bookshelf', x: 27, y: 17),
      HousePlacement(itemId: 'plant', x: 16, y: 17),
      HousePlacement(itemId: 'rug_round', x: 18, y: 20),
    ], {
      startRoomId,
    }, motto: tr('시험 합격!'), parts: [(7.5, 8.0, TaskCategory.exercise), (9.0, 10.0, TaskCategory.study)]);
    final b = bot(tr('몽글'), Species.rabbit, 3, null, 0, 40, [
      HousePlacement(itemId: 'desk_pink', x: 21, y: 17),
      HousePlacement(itemId: 'treadmill', x: 14, y: 18),
      HousePlacement(itemId: 'plant', x: 27, y: 17),
    ], {
      startRoomId,
    }, motto: tr('매일 30분 달리기'), parts: [(7.0, 7.5, TaskCategory.exercise), (12.5, 12.67, TaskCategory.life)]);
    for (final (uid, card) in [('bot-tori', a), ('bot-mong', b)]) {
      cards[uid] = card;
      register(uid);
      bots.add(uid);
    }
  }

  String? codeOf(String uid) {
    for (final e in codes.entries) {
      if (e.value == uid) return e.key;
    }
    return null;
  }
}

/// 기기 안 가짜 서버를 쓰는 친구 연결.
class FakeFriendService extends FriendService {
  FakeFriendService({FakeFriendHub? hub, this.uid = 'me', this.demo = true, DateTime Function()? clock})
      : hub = hub ?? FakeFriendHub(),
        _clock = clock ?? DateTime.now;

  final FakeFriendHub hub;
  final String uid;
  final DateTime Function() _clock;
  @override
  final bool demo;

  String? _code;
  bool _ready = false;

  @override
  bool get ready => _ready;
  @override
  String? get myCode => _code;

  @override
  List<FriendEntry> get entries => [
        for (final e in (hub.links[uid] ?? const <String, FriendLink>{}).entries)
          FriendEntry(
            uid: e.key,
            link: e.value,
            code: hub.codeOf(e.key),
            // 서로 친구가 아니면 이름과 펫만(집·지금 하는 일은 친구에게만).
            card: switch (hub.cards[e.key]) {
              null => null,
              final c when e.value == FriendLink.friend => c,
              final c => c.faceOnly,
            },
          ),
      ];

  @override
  Future<void> start() async {
    if (_ready) return;
    if (demo) {
      hub.seedDemo(_clock());
      // 체험판: 친구 하나와 받은 요청 하나가 있는 상태로 시작해 두 화면을 다 볼 수 있게.
      if ((hub.links[uid] ?? {}).isEmpty) {
        hub._set(uid, 'bot-tori', FriendLink.friend);
        hub._set('bot-tori', uid, FriendLink.friend);
        hub._set(uid, 'bot-mong', FriendLink.incoming);
        hub._set('bot-mong', uid, FriendLink.outgoing);
      }
    }
    _code = hub.register(uid);
    hub._listeners.add(notifyListeners);
    _ready = true;
    notifyListeners();
  }

  @override
  void dispose() {
    hub._listeners.remove(notifyListeners);
    super.dispose();
  }

  @override
  Future<void> publish(HouseCard card) async {
    // 진짜 서버처럼 글로 바꿨다 읽는다(받는 쪽 다듬기도 함께 시험된다).
    hub.cards[uid] = HouseCard.fromJson(card.toJson());
    hub.changed();
  }

  @override
  Future<FriendAddResult> request(String rawCode) async {
    final code = normalizeFriendCode(rawCode);
    if (code == null) return FriendAddResult.badCode;
    return hub.request(uid, code);
  }

  @override
  Future<void> accept(String from) async => hub.accept(uid, from);
  @override
  Future<void> decline(String from) async => hub.cut(uid, from);
  @override
  Future<void> remove(String other) async => hub.cut(uid, other);
  @override
  Future<void> block(String other) async => hub.block(uid, other);

  @override
  Future<void> report(String other, FriendReport why) async {
    hub.reports.add((uid, other, why));
    hub.block(uid, other);
  }

  @override
  Future<void> deleteAccount() async {
    hub.delete(uid);
    hub._listeners.remove(notifyListeners);
    _code = null;
    _ready = false;
    notifyListeners();
  }
}
