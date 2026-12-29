import 'package:flutter/material.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/friend_sync.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/friend_words.dart';
import 'package:haru_sprout/ui/screens/friends_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/friend_service.dart';
import 'package:haru_sprout/domain/friends.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  HouseCard card(String name, {TaskCategory? a, DateTime? since, String? title}) => HouseCard(
        name: name,
        species: Species.cat,
        stage: 3,
        house: [HousePlacement(itemId: 'desk_wood', x: 21, y: 17)],
        activity: a,
        since: since,
        title: title,
        todayMinutes: 75,
      );

  test('친구 코드: 대소문자·하이픈 허용, 헷갈리는 글자·길이 틀리면 거절', () {
    expect(normalizeFriendCode('k7m-2qx'), 'K7M2QX');
    expect(normalizeFriendCode('K7M 2QX'), 'K7M2QX');
    expect(normalizeFriendCode('K7M2Q'), isNull);
    expect(normalizeFriendCode('K0M2QX'), isNull);
    expect(prettyFriendCode('K7M2QX'), 'K7M-2QX');
  });

  test('요청 → 수락 → 서로 친구, 친구만 집 카드를 본다', () async {
    final hub = FakeFriendHub();
    final a = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final b = FakeFriendService(hub: hub, uid: 'b', demo: false);
    await a.start();
    await b.start();
    await a.publish(card('콩이', a: TaskCategory.study, since: DateTime.now(), title: '영어'));
    expect(await b.request('nope00'), FriendAddResult.badCode);
    expect(await b.request(b.myCode!), FriendAddResult.self);
    expect(await b.request(a.myCode!.toLowerCase()), FriendAddResult.sent);
    expect(await b.request(a.myCode!), FriendAddResult.already);
    expect(a.incoming.single.uid, 'b');
    // 요청 중엔 이름·펫만, 집과 지금 하는 일은 안 보인다.
    expect(b.outgoing.single.card!.house, isEmpty);
    expect(b.outgoing.single.card!.activity, isNull);
    await a.accept('b');
    expect(a.friends.single.uid, 'b');
    final seen = b.friends.single.card!;
    expect(seen.name, '콩이');
    expect(seen.house.single.itemId, 'desk_wood');
    expect(seen.statusLine(DateTime.now()), startsWith('영어 중'));
  });

  test('서로 요청하면 바로 친구, 차단하면 다시 요청 못 함', () async {
    final hub = FakeFriendHub();
    final a = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final b = FakeFriendService(hub: hub, uid: 'b', demo: false);
    await a.start();
    await b.start();
    await a.request(b.myCode!);
    expect(await b.request(a.myCode!), FriendAddResult.friends);
    await a.block('b');
    expect(a.friends, isEmpty);
    expect(b.friends, isEmpty);
    expect(await b.request(a.myCode!), FriendAddResult.unavailable);
  });

  test('계정 지우면 친구 관계와 카드가 사라진다', () async {
    final hub = FakeFriendHub();
    final a = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final b = FakeFriendService(hub: hub, uid: 'b', demo: false);
    await a.start();
    await b.start();
    await a.publish(card('콩이'));
    await b.request(a.myCode!);
    await a.accept('b');
    final old = a.myCode;
    await a.deleteAccount();
    expect(b.friends, isEmpty);
    expect(hub.cards['a'], isNull);
    expect(a.ready, isFalse);
    expect(a.myCode, isNull);
    await a.start();
    expect(a.myCode, isNot(old));
  });

  test('집 카드 저장·읽기: 모르는 가구는 빼고, 오래된 기록 중은 쉬는 중', () {
    final now = DateTime(2026, 12, 21, 21);
    final j = card('콩이', a: TaskCategory.hobby, since: now.subtract(const Duration(minutes: 32))).toJson();
    (j['h'] as List).add({'id': 'future_sofa_9000', 'x': 1, 'y': 1});
    final back = HouseCard.fromJson(j);
    expect(back.house.length, 1);
    expect(back.statusLine(now), '취미 중 · 32분째');
    expect(back.statusLine(now.add(const Duration(hours: 7))), '쉬는 중 · 오늘 1시간 15분');
    expect(HouseCard.fromJson(card('콩이').toJson()).statusLine(now), '쉬는 중 · 오늘 1시간 15분');
  });

  test('체험판: 연습 친구 하나와 받은 요청 하나, 체험 친구는 요청하면 스스로 수락', () async {
    final hub = FakeFriendHub();
    final me = FakeFriendService(hub: hub, uid: 'me');
    await me.start();
    expect(me.friends.single.uid, 'bot-tori');
    expect(me.incoming.single.uid, 'bot-mong');
    await me.decline('bot-mong');
    expect(await me.request(hub.codeOf('bot-mong')!), FriendAddResult.sent);
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    expect(me.friends.length, 2);
  });

  test('오늘 시계 조각은 저장·읽기 그대로, 이름은 담지 않는다', () {
    final k = HouseCard(name: '콩이', species: Species.cat, stage: 2, day: '2026-12-21', parts: [(9.0, 10.5, TaskCategory.study)], goal: 0.5);
    final back = HouseCard.fromJson(k.toJson());
    expect(back.day, '2026-12-21');
    expect(back.parts.single, (9.0, 10.5, TaskCategory.study));
    expect(back.goal, 0.5);
  });

  test('남이 올린 이상한 카드에도 멈추지 않고, 값은 범위 안으로 맞춘다', () {
    final now = DateTime(2026, 12, 21, 21);
    final k = HouseCard.fromJson({
      'n': '가' * 500, 'sp': 'cat', 'st': 99, 'm': 7, 'h': ['x', {'id': 3}, {'id': 'desk_wood', 'x': 'a', 'y': 1}, {'id': 'desk_wood', 'x': 21, 'y': 17}],
      'r': ['a', 777, 4], 'rt': 'x', 'w': [1], 'a': 5, 't': ['x'], 's': '언젠가', 'tm': -5, 'sk': 'x', 'd': 9,
      'p': [[1, 2], [5.0, 3.0, 'study'], [-1, 2, 'study'], ['a', 'b', 'c'], [9, 10, 'study']], 'g': 40,
    });
    expect(k.name.length, 17);
    expect(k.stage, Species.cat.lastStage);
    expect(k.house, hasLength(1));
    expect(k.rooms, {startRoomId, 4});
    expect(k.todayMinutes, 0);
    expect(k.parts, hasLength(1));
    expect(k.goal, 1.0);
    expect(k.busyAt(now), isFalse);
    expect(HouseCard.fromJson({}).name, '');
    // 친구 시계가 한 시간 빨라 '아직 오지 않은' 기록은 믿지 않고, 1분 빠른 것은 0분째로 본다.
    HouseCard at(Duration d) => HouseCard(name: 'a', species: Species.cat, stage: 1, activity: TaskCategory.study, since: now.add(d));
    expect(at(const Duration(hours: 1)).busyAt(now), isFalse);
    expect(at(const Duration(minutes: 1)).statusLine(now), '학습 중 · 0분째');
  });

  test('거친 말은 가리고 보통 말은 그대로 둔다', () {
    expect(softenWords('병 신 토끼'), isNot(contains('병')));
    expect(softenWords('F.u.c.k you'), isNot(contains('u.c')));
    for (final ok in ['시발점 찾기', '새끼 고양이', 'Scunthorpe', '영어 단어 외우기', '걸레질', 'Shiitake', '합격하기!']) {
      expect(softenWords(ok), ok);
    }
  });

  test('신고하면 까닭이 남고 차단된다', () async {
    final hub = FakeFriendHub();
    final a = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final b = FakeFriendService(hub: hub, uid: 'b', demo: false);
    await a.start();
    await b.start();
    await b.request(a.myCode!);
    await a.report('b', FriendReport.spam);
    expect(hub.reports.single, ('a', 'b', FriendReport.spam));
    expect(a.incoming, isEmpty);
    expect(await b.request(a.myCode!), FriendAddResult.unavailable);
  });

  testWidgets('시작하기 전에는 연결하지 않고, 그만두면 계정이 지워진다', (t) async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 21, 12));
    await c.load();
    await c.onboard(goal: 'g', species: Species.cat, petName: '나비');
    final hub = FakeFriendHub();
    final f = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final sync = FriendSync(c, f);
    await t.pumpWidget(MaterialApp(home: Builder(builder: (ctx) => TextButton(onPressed: () => openFriends(ctx, c, f), child: const Text('열기')))));
    await t.tap(find.text('열기'));
    await t.pumpAndSettle();
    expect(f.ready, isFalse);
    expect(hub.cards, isEmpty);
    await t.tap(find.byKey(const Key('friendBegin')));
    await t.pumpAndSettle();
    expect(f.ready, isTrue);
    expect(hub.cards['a']!.name, '나비');
    expect(hub.cards['a']!.motto, isNull);
    // 다음에 앱을 켜면 친구 화면을 안 열어도 이어서 연결한다.
    final f2 = FakeFriendService(hub: hub, uid: 'a', demo: false);
    final sync2 = FriendSync(c, f2);
    await t.pump();
    expect(f2.ready, isTrue);
    sync2.dispose();

    await t.scrollUntilVisible(find.byKey(const Key('friendQuit')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('friendQuit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('friendQuitConfirm')));
    await t.pumpAndSettle();
    expect(find.text('열기'), findsOneWidget);
    expect(c.friendsOn, isFalse);
    expect(hub.cards, isEmpty);
    expect(hub.codes, isEmpty);
    sync.dispose();
    await t.pumpWidget(const SizedBox());
  });
}
