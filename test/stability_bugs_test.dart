import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/analytics.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/friend_service.dart';
import 'package:haru_sprout/data/friend_sync.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/events.dart';
import 'package:haru_sprout/domain/friends.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/notices.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/friends_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 1-2 점검(사용자 "영역별로 앱의 버그를 찾고 고치도록 해")에서 고친 것들: 저장·날짜·친구·화면.
class _Full extends MemoryStorage {
  @override
  Future<void> save(AppState state) async => throw StateError('자리 없음');
}

void main() {
  late DateTime now;
  late AppController c;
  setUp(() async {
    now = DateTime(2027, 1, 2, 9);
    c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '합격', species: Species.cat, petName: '나비');
  });

  Future<void> record(int minutes) async {
    await c.start(c.state.tasks.first.id);
    now = now.add(Duration(minutes: minutes));
    await c.stop();
  }

  test('저장 공간이 모자란 채 지난 날 도장을 챙겨도 앱은 열린다', () async {
    await record(30);
    final s = _Full()..saved = AppState.fromJsonString(c.state.toJsonString());
    now = now.add(const Duration(days: 1));
    final again = AppController(storage: s, clock: () => now);
    await again.load();
    expect(again.autoStamped, hasLength(1));
    expect(again.saveFailed, isTrue);
  });

  test('일기를 이모지 가운데에서 자르지 않는다', () async {
    await c.setNote(c.todayKey, '가${'😀' * 120}');
    expect(c.state.notes[c.todayKey]!.characters.length, 100);
    expect(c.state.notes[c.todayKey]!.endsWith('😀'), isTrue);
  });

  test('백업을 불러왔다 되돌리면 백업의 지난 도장 알림이 남지 않는다', () async {
    await record(30);
    final backup = c.exportBackup();
    now = now.add(const Duration(days: 2));
    final other = AppController(storage: MemoryStorage(), clock: () => now);
    await other.load();
    await other.onboard(goal: 'g', species: Species.rabbit, petName: '토토');
    await other.restoreBackup(other.readBackup(backup)!);
    expect(other.autoStamped, isNotEmpty);
    await other.undoRestore();
    expect(other.autoStamped, isEmpty);
  });

  test('친구 연결은 백업을 따라 켜지거나 꺼지지 않는다', () async {
    final off = c.exportBackup();
    await c.setFriendsOn(true);
    final on = c.exportBackup();
    await c.restoreBackup(c.readBackup(off)!);
    expect(c.friendsOn, isTrue);
    await c.setFriendsOn(false);
    await c.restoreBackup(c.readBackup(on)!);
    expect(c.friendsOn, isFalse);
  });

  test('새벽 4시를 걸쳐 한 기록도 그날 고칠 수 있다', () async {
    now = DateTime(2027, 1, 3, 3, 30);
    await record(60);
    final s = c.sortedSessionsOn('2027-01-03').single;
    expect(c.recordTimeError(s.start, s.end), isNotNull);
    final (_, err) = await c.editSession(s, s.taskId, s.start, s.end.subtract(const Duration(minutes: 10)));
    expect(err, isNull);
    expect(c.creditedToday, 50);
    final t = c.sortedSessionsOn('2027-01-03').single;
    expect(c.recordTimeError(t.start.subtract(const Duration(minutes: 5)), t.end, ignore: t), isNotNull);
  });

  test('기록 중 쉰 구간은 시간대가 바뀌어도 맞게 세계 표준시로 적는다', () async {
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 10));
    await c.pauseActive();
    now = now.add(const Duration(minutes: 10));
    await c.resumeActive();
    final a = (jsonDecode(c.state.toJsonString()) as Map)['active'] as Map;
    expect((a['breaks'] as List).single, everyElement(endsWith('Z')));
    final back = AppState.fromJsonString(c.state.toJsonString()).active!;
    expect(back.breaks.single.$1.isUtc, isFalse);
    expect(back.breaks, c.state.active!.breaks);
    // 친구에게는 쉰 시간을 뺀 만큼만 '몇 분째'로 보인다.
    now = now.add(const Duration(minutes: 5));
    expect(now.difference(c.myHouseCard()!.since!).inMinutes, 15);
  });

  test('알림은 같은 21:30이라도 시간대가 다르면 다시 건다', () {
    final at = DateTime(2027, 1, 2, 21, 30);
    expect(Notice(1, at, 'a', 'b').key, contains(at.toUtc().toIso8601String()));
  });

  test('2월 29일 생일은 윤년이 아니면 28일에 챙긴다', () {
    expect(eventOn(DateTime(2027, 2, 28), birthday: '02-29', petName: '콩')?.id, 'birthday');
    expect(eventOn(DateTime(2028, 2, 28), birthday: '02-29', petName: '콩'), isNull);
    expect(eventOn(DateTime(2028, 2, 29), birthday: '02-29', petName: '콩')?.id, 'birthday');
  });

  test('깨진 저장본 오류에 사용자가 쓴 글이 남지 않는다', () {
    Analytics.errors.clear();
    try {
      AppState.fromJsonString('{"goal":"비밀 다짐",,}');
    } catch (e, st) {
      Analytics.error(e, st, where: 'load');
    }
    expect(Analytics.errors.single, isNot(contains('비밀')));
  });

  test('친구가 어제 올린 기록은 오늘 것으로 보이지 않는다', () {
    HouseCard at(DateTime u) => HouseCard(name: '토리', species: Species.cat, stage: 2, todayMinutes: 70, streak: 9, updated: u);
    final t = DateTime(2027, 1, 5, 10);
    expect(at(DateTime(2027, 1, 5, 9)).statusLine(t), contains('1시간 10분'));
    expect(at(DateTime(2027, 1, 4, 22)).statusLine(t), '쉬는 중');
    expect(at(DateTime(2027, 1, 4, 22)).streakAt(t), 9);
    expect(at(DateTime(2027, 1, 2, 22)).streakAt(t), 0);
    // 새벽 4시 전은 아직 같은 하루다.
    expect(at(DateTime(2027, 1, 4, 22)).todayMinutesAt(DateTime(2027, 1, 5, 3)), 70);
  });

  test('친구를 그만두면 카드를 올리지 않고, 다시 시작하면 새로 올린다', () async {
    final hub = FakeFriendHub();
    final f = FakeFriendService(hub: hub, demo: false);
    await c.setFriendsOn(true);
    final sync = FriendSync(c, f);
    await f.start();
    await sync.push();
    expect(hub.cards, contains('me'));
    await f.deleteAccount();
    await c.setFriendsOn(false);
    await f.start();
    await sync.push();
    expect(hub.cards, isEmpty);
    await c.setFriendsOn(true);
    await sync.push();
    expect(hub.cards, contains('me'));
    sync.dispose();
  });

  testWidgets('친구 집을 보는 동안 친구가 기록을 시작하면 바로 바뀐다', (t) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final hub = FakeFriendHub();
    final me = FakeFriendService(hub: hub, demo: false), you = FakeFriendService(hub: hub, uid: 'you', demo: false);
    await me.start();
    await you.start();
    await me.request(you.myCode!);
    await you.accept('me');
    HouseCard card(TaskCategory? a) => HouseCard(
        name: '토리', species: Species.cat, stage: 2, activity: a, since: a == null ? null : DateTime.now().subtract(const Duration(minutes: 3)), updated: DateTime.now());
    await you.publish(card(null));
    await t.pumpWidget(MaterialApp(home: FriendHouseScreen(entry: me.friends.single, controller: c, friends: me)));
    expect(tester(t), '쉬는 중');
    await you.publish(card(TaskCategory.study));
    await t.pump();
    expect(tester(t), '학습 중 · 3분째');
    await you.remove('me'); // 보는 사이 친구가 끊겨도 멈추지 않는다
    await t.pump();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('다짐에 이모지를 넣어도 액자가 깨지지 않는다', (t) async {
    await initializeDateFormatting();
    await c.updateGoal('합격😀 👨‍👩‍👧 화이팅');
    c.state
      ..tutorialDone = true
      ..entered = true;
    await t.pumpWidget(HaruApp(controller: c));
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  });

  testWidgets('좁은 폰에서 글자를 키워도 알 상점 칸이 넘치지 않는다', (t) async {
    await initializeDateFormatting();
    t.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAllTestValues();
    });
    c.state
      ..tutorialDone = true
      ..entered = true;
    await t.pumpWidget(HaruApp(controller: c));
    await t.tap(find.text('상점'));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('shopGroup-egg')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.byKey(const Key('egg-sprout')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  });
}

String? tester(WidgetTester t) => t.widget<Text>(find.byKey(const Key('friendHouseStatus'))).data;
