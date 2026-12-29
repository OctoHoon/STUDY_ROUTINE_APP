import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/rules.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/keep_words.dart';
import 'package:haru_sprout/ui/screens/missed_stamps.dart';
import 'package:haru_sprout/ui/screens/records_screen.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/widgets/check_in.dart';

/// 켜 둔 채 잊은 기록과 며칠 만에 돌아온 날(12-29 사용자).
void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late DateTime now;
  late MemoryStorage store;

  Future<AppController> open() async {
    final c = AppController(storage: store, clock: () => now);
    await c.load();
    return c;
  }

  Future<AppController> fresh({int target = 60, int days = TaskItem.everyDay}) async {
    now = DateTime(2026, 12, 7, 14); // 월요일
    store = MemoryStorage();
    final c = await open();
    await c.onboard(goal: '시험 합격', species: Species.rabbit, petName: '보리');
    for (final t in [...c.state.tasks]) {
      await c.removeTask(t.id);
    }
    await c.addTask('영어', TaskCategory.study, target, days: days);
    await c.markEntered();
    await c.setTutorialDone(true);
    return c;
  }

  group('켜 둔 채 잊은 기록', () {
    test('50시간 뒤에 40분만 남기면 켠 날에 들어가고 그날 도장을 찍는다', () async {
      var c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = now.add(const Duration(hours: 50));
      c = await open();
      expect(c.needsCheckIn, true);
      expect(c.activeForgotten, true);
      final r = await c.stop(endAt: c.activeEndAt(40));
      expect(r!.rawMinutes, 40);
      expect(r.welcomeBackSeeds, 0);
      expect(c.creditedOn('2026-12-07'), 40);
      expect(c.creditedToday, 0);
      await c.settleMissedDays();
      expect(c.state.stamps, {'2026-12-07'});
      expect(c.autoStamped.single.day, '2026-12-07');
      expect(missedStampNote(c.autoStamped, c.todayKey), '12월 7일 마감을 깜빡했지? 그날 도장 찍어 뒀어!');
    });

    test('목표를 채운 만큼 남기면 켠 날의 목표 보너스와 모두 달성 보너스를 받는다', () async {
      final c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = now.add(const Duration(hours: 50));
      final r = await c.stop(endAt: c.activeEndAt(60));
      expect(r!.reward.goalBonusSeeds, 12);
      await c.settleMissedDays();
      expect(c.autoStamped.single.perfectSeeds, 60);
      expect(c.goalMetOn('2026-12-07'), true);
    });

    test('쉰 시간을 건너뛰어 끝 시각을 셈하고, 뒤에 쉰 시간은 빼지 않는다', () async {
      final c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = DateTime(2026, 12, 7, 14, 30);
      await c.pauseActive();
      now = DateTime(2026, 12, 7, 14, 50);
      await c.resumeActive();
      now = DateTime(2026, 12, 7, 16);
      await c.pauseActive();
      now = DateTime(2026, 12, 7, 16, 30);
      await c.resumeActive();
      now = DateTime(2026, 12, 7, 23);
      expect(c.activeEndAt(30), DateTime(2026, 12, 7, 14, 30));
      expect(c.activeEndAt(60), DateTime(2026, 12, 7, 15, 20));
      expect(c.activeEndAt(110), DateTime(2026, 12, 7, 16, 40));
      final r = await c.stop(endAt: c.activeEndAt(60));
      expect(r!.rawMinutes, 60);
      expect(c.state.sessions.single.restMinutes, 20);
      // 쉰 20분은 하루 시계에 빈칸으로 남는다.
      expect([for (final b in c.timeBlocksOn('2026-12-07')) (b.$1.hour, b.$1.minute, b.$2.hour, b.$2.minute)],
          [(14, 0, 14, 30), (14, 50, 15, 20)]);
    });

    test('쉬는 중에 잊었으면 쉬기 전까지만 남는다', () async {
      var c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = DateTime(2026, 12, 7, 14, 25);
      await c.pauseActive();
      now = DateTime(2026, 12, 9, 9);
      c = await open();
      expect(c.needsCheckIn, true);
      final r = await c.stop();
      expect(r!.rawMinutes, 25);
      expect(c.state.sessions.single.end, DateTime(2026, 12, 7, 14, 25));
      expect(c.creditedOn('2026-12-07'), 25);
    });

    test("'계속 하는 중'이면 3시간 더 집중한 뒤에 다시 묻고, 앱을 다시 열어도 기억한다", () async {
      var c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = now.add(const Duration(minutes: 179));
      expect(c.needsCheckIn, false);
      now = now.add(const Duration(minutes: 1));
      expect(c.needsCheckIn, true);
      await c.keepGoing();
      c = await open();
      now = now.add(const Duration(minutes: 179));
      expect(c.needsCheckIn, false);
      now = now.add(const Duration(minutes: 1));
      expect(c.needsCheckIn, true);
    });

    test('예전 저장본에서 이어진 쉰 시간(언제인지 모름)도 뺀다', () async {
      final c = await fresh();
      c.state.active = ActiveSession.fromJson({'taskId': c.state.tasks.single.id, 'start': '2026-12-07T14:00:00', 'paused': 600});
      now = DateTime(2026, 12, 7, 15);
      expect(c.activeElapsed.inMinutes, 50);
      expect(c.activeEndAt(50), DateTime(2026, 12, 7, 15));
    });

    test('처음 골라 둘 시간은 목표까지 남은 만큼', () {
      expect(checkInDefaultMinutes(elapsed: 3000, target: 60, doneBefore: 20), 40);
      expect(checkInDefaultMinutes(elapsed: 3000, target: 60, doneBefore: 60), 180);
      expect(checkInDefaultMinutes(elapsed: 200, target: 240, doneBefore: 0), 200);
    });

    testWidgets('화면: 몇 시간째라고 하지 않고 얼마나 했는지 묻고, 끝내면 보상과 지난 도장을 차례로 보여 준다', (t) async {
      final c = await fresh();
      await c.start(c.state.tasks.single.id);
      now = now.add(const Duration(hours: 50));
      await t.pumpWidget(HaruApp(controller: c));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(find.text(keepWords('기록이 켜진 채로 있었어요')), findsOneWidget);
      expect(find.textContaining('50시간'), findsNothing);
      expect(find.textContaining(keepWords('14:00에')), findsOneWidget);
      expect(find.byKey(const Key('checkInKeep')), findsNothing);
      expect(find.text('1시간'), findsOneWidget);
      await t.tap(find.byKey(const Key('checkInMinus')));
      await t.pump();
      expect(find.text('55분'), findsOneWidget);
      await t.tap(find.byKey(const Key('checkInEnd')));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('rewardOk')), findsOneWidget);
      expect(find.byKey(const Key('streakCard')), findsNothing);
      await t.tap(find.byKey(const Key('rewardOk')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(find.byKey(const Key('streakCard')), findsOneWidget);
      expect(find.textContaining('그날까지 연속 1일'), findsOneWidget);
      await t.tap(find.byKey(const Key('stampOk')));
      await t.pump(const Duration(seconds: 1));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  });

  group('며칠 만에 돌아온 날', () {
    Future<void> record(AppController c, int minutes) async {
      await c.start(c.state.tasks.first.id);
      now = now.add(Duration(minutes: minutes));
      await c.stop();
    }

    test('사흘 넘게 비웠으면 선물 이야기로 반기고, 첫 기록에 선물을 준다', () async {
      var c = await fresh();
      await record(c, 30);
      await c.closeDay();
      now = DateTime(2026, 12, 11, 10);
      c = await open();
      expect(c.takeGreeting(), contains('씨앗 ${Rules.welcomeBackSeeds}개 선물'));
      await c.start(c.state.tasks.first.id);
      now = now.add(const Duration(minutes: 10));
      expect((await c.stop())!.welcomeBackSeeds, Rules.welcomeBackSeeds);
    });

    test('할 일만 만들고 며칠 만에 와도 반긴다', () async {
      var c = await fresh();
      now = DateTime(2026, 12, 12, 10);
      c = await open();
      expect(c.takeGreeting(), '왔구나! 우리 5분만 같이 해 볼까?');
    });

    test('앱을 켜 둔 채 날이 바뀌어도 어제 도장을 찍고 연속이 이어진다', () async {
      final c = await fresh();
      await record(c, 30);
      now = DateTime(2026, 12, 8, 9);
      expect(c.streak, 0);
      expect(c.checkDayChange(), true);
      expect(c.state.stamps, {'2026-12-07'});
      expect(c.streak, 1);
      expect(missedStampNote(c.autoStamped, c.todayKey), '어제 마감을 깜빡했지? 도장 찍어 뒀어!');
      expect(c.checkDayChange(), false);
    });
  });

  group('지난 날은 그대로 둔다', () {
    test('다음 날 목표를 바꾸거나 할 일을 지워도 지난 달성과 이름은 그대로', () async {
      var c = await fresh();
      final id = c.state.tasks.single.id;
      await c.start(id);
      now = now.add(const Duration(hours: 1));
      await c.stop();
      expect(c.goalMetOn('2026-12-07'), true);
      now = DateTime(2026, 12, 8, 9);
      c = await open();
      await c.updateTask(id, targetMinutes: 240);
      expect(c.goalMetOn('2026-12-07'), true);
      expect(c.goalMinutesOn('2026-12-07'), 60);
      await c.addTask('독서', TaskCategory.hobby, 30);
      await c.removeTask(id);
      c = await open();
      expect(c.goalMetOn('2026-12-07'), true);
      expect(c.recordTask(id)!.title, '영어');
      expect(c.taskById(id), isNull);
      expect(c.segmentsOn('2026-12-07'), [(TaskCategory.study, 60)]);
      expect(c.exportCsv(), contains('"영어"'));
    });

    test('할 일이 없는 요일은 연속 출석을 끊지 않는다', () async {
      var c = await fresh(days: 1); // 월요일만
      await c.start(c.state.tasks.single.id);
      now = now.add(const Duration(hours: 1));
      await c.stop();
      await c.closeDay();
      now = DateTime(2026, 12, 10, 9); // 목요일
      c = await open();
      expect(c.restDayToday, true);
      expect(c.streak, 1);
      now = DateTime(2026, 12, 14, 9); // 다음 월요일
      c = await open();
      expect(c.streak, 1);
      now = DateTime(2026, 12, 15, 9); // 월요일을 건너뛰면 끊긴다
      c = await open();
      expect(c.streak, 0);
      expect(AppState.fromJsonString(c.state.toJsonString()).restDays, c.state.restDays);
    });
  });

  test('쉰 시간이 있는 기록을 고쳐도 쉰 시간은 빠진 채로 있다', () async {
    final c = await fresh();
    await c.start(c.state.tasks.single.id);
    now = DateTime(2026, 12, 7, 14, 20);
    await c.pauseActive();
    now = DateTime(2026, 12, 7, 14, 40);
    await c.resumeActive();
    now = DateTime(2026, 12, 7, 15);
    await c.stop();
    final s = c.state.sessions.single;
    final (r, err) = await c.editSession(s, s.taskId, DateTime(2026, 12, 7, 14, 5), DateTime(2026, 12, 7, 15));
    expect(err, isNull);
    expect(r!.rawMinutes, 35);
    expect(c.state.sessions.single.restMinutes, 20);
    expect(c.state.sessions.single.breaks, hasLength(1));
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('할 일 고치기 창 바깥을 눌러 닫으면 지울지 묻지 않고 그대로 둔다', (t) async {
    final c = await fresh();
    await t.pumpWidget(MaterialApp(home: TasksScreen(controller: c, pushed: true)));
    await t.tap(find.byKey(Key('edit-${c.state.tasks.single.id}')));
    await settle(t);
    expect(find.byKey(const Key('saveTask')), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await settle(t);
    expect(find.byKey(const Key('saveTask')), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.state.tasks, hasLength(1));
  });

  testWidgets('저장을 안 누르고 창을 내려도 쓰던 일기는 남고, 오지 않은 날은 휴가만 정할 수 있다', (t) async {
    final c = await fresh();
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => Column(children: [
                      TextButton(onPressed: () => showDaySheet(ctx, c, DateTime(2026, 12, 7)), child: const Text('오늘')),
                      TextButton(onPressed: () => showDaySheet(ctx, c, DateTime(2026, 12, 9)), child: const Text('모레')),
                    ])))));
    await t.tap(find.text('오늘'));
    await settle(t);
    await t.enterText(find.byKey(const Key('noteField')), '비가 왔다');
    await t.tapAt(const Offset(10, 5));
    await settle(t);
    expect(c.noteOn('2026-12-07'), '비가 왔다');
    await t.tap(find.text('모레'));
    await settle(t);
    expect(find.byKey(const Key('noteField')), findsNothing);
    await t.tap(find.text('휴가로 지정'));
    await settle(t);
    expect(c.state.vacations, {'2026-12-09'});
  });
}
