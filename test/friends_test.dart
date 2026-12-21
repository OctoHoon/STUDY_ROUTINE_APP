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
}
