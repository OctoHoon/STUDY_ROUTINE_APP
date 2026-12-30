import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/mood.dart';
import 'package:haru_sprout/domain/rules.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/records_screen.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/theme.dart';
import 'package:haru_sprout/ui/widgets/forgot_record.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 체크만 하는 할 일(12-30): 보상은 시간에만, 모두 달성에는 체크도, 체크뿐인 날은 모두 체크하면 도장.
void main() {
  late DateTime now;
  late MemoryStorage storage;
  late AppController c;

  setUpAll(initializeDateFormatting);
  setUp(() async {
    now = DateTime(2026, 12, 7, 9);
    storage = MemoryStorage();
    c = AppController(storage: storage, clock: () => now);
    await c.load();
    await c.onboard(goal: '', species: Species.rabbit, petName: '');
    c.state.tasks.clear();
  });

  Future<TaskItem> check([String title = '약 먹기', int days = TaskItem.everyDay]) async {
    await c.addTask(title, TaskCategory.life, 30, days: days, check: true);
    return c.state.tasks.last;
  }

  Future<TaskItem> timed(int m) async {
    await c.addTask('공부', TaskCategory.study, m);
    return c.state.tasks.last;
  }

  Future<void> record(TaskItem t, int m) async {
    await c.start(t.id);
    now = now.add(Duration(minutes: m));
    await c.stop();
  }

  (int, int) wallet() => (c.state.seeds, c.state.sunshine);

  test('체크는 씨앗·햇살을 주지 않고, 여러 개 만들어도 그대로다', () async {
    for (var i = 0; i < 5; i++) {
      final t = await check('체크 $i');
      expect(t.targetMinutes, 0);
      expect(await c.toggleCheck(t.id), isTrue);
    }
    expect(wallet(), (0, 0));
    expect(c.checkCountToday, (5, 5));
    expect(c.mood, Mood.happy);
    await c.start(c.state.tasks.first.id);
    expect(c.state.active, isNull);
  });

  test('시간 재는 할 일이 있는 날은 체크만으로 도장을 못 찍고, 시간 목표도 그대로다', () async {
    final m = await check(), s = await timed(30);
    await c.toggleCheck(m.id);
    expect(c.canStampToday, isFalse);
    expect(c.todayGoalMinutes, 30);
    await record(s, 30);
    expect(c.canStampToday, isTrue);
    expect(c.goalMetOn(c.todayKey), isTrue);
  });

  test('모두 달성 보너스는 체크까지 해야 받고, 크기는 시간 목표만큼이다', () async {
    final m = await check(), s = await timed(30);
    await record(s, 30);
    expect(c.perfectReadyToday, isNull);
    expect(c.tasksLeftToday, 1);
    await c.toggleCheck(m.id);
    expect(c.perfectReadyToday, (Rules.perfectDaySeedsFor(30), Rules.perfectDaySunshineFor(30)));
    await c.toggleCheck(m.id);
    expect(c.perfectReadyToday, isNull);
    await c.toggleCheck(m.id);
    expect((await c.closeDay())!.perfectSeeds, Rules.perfectDaySeedsFor(30));
    // 풀었다 다시 해도 또 받지 않는다.
    await c.toggleCheck(m.id);
    await c.toggleCheck(m.id);
    expect(await c.closeDay(), isNull);
  });

  test('체크뿐인 날은 모두 체크하면 도장만 받는다', () async {
    final a = await check('약'), b = await check('물');
    await c.toggleCheck(a.id);
    expect(c.canStampToday, isFalse);
    expect(c.goalMetOn(c.todayKey), isFalse);
    await c.toggleCheck(b.id);
    expect(c.canStampToday, isTrue);
    expect(c.goalMetOn(c.todayKey), isTrue);
    final r = (await c.closeDay())!;
    expect((r.attendanceSeeds, r.perfectSeeds, r.totalSunshine), (Rules.attendanceSeeds, 0, Rules.attendanceSunshine));
    expect(c.dailySunshineAtGoal, Rules.attendanceSunshine);
  });

  test('마감을 잊어도 체크뿐인 날의 도장을 대신 찍고, 다 못 한 날은 나중에 할 일을 고쳐도 안 찍는다', () async {
    final a = await check('약'), b = await check('물');
    await c.toggleCheck(a.id); // 7일: 하나 남음
    now = DateTime(2026, 12, 8, 9);
    c.checkDayChange();
    expect(c.autoStamped, isEmpty);
    await c.toggleCheck(a.id);
    await c.toggleCheck(b.id); // 8일: 모두 함
    now = DateTime(2026, 12, 9, 9);
    await c.removeTask(b.id);
    final again = AppController(storage: storage, clock: () => now);
    await again.load();
    expect(again.autoStamped.map((r) => r.day), ['2026-12-08']);
    expect(again.state.stamps, {'2026-12-08'});
    expect(again.goalMetOn('2026-12-07'), isFalse);
    expect(again.goalMetOn('2026-12-08'), isTrue);
    expect(again.goalMetOn('2026-12-06'), isFalse);
    // 지운 할 일도 지난 날에 이름이 남는다.
    expect(again.checksOn('2026-12-08').map((e) => e.$1?.title), ['약', '물']);
    expect(again.exportCsv(), contains('2026-12-08,09:00,"물"'));
  });

  test('저장했다 읽어도 그대로, 예전 저장본은 모두 시간 재는 할 일', () async {
    final t = await check();
    await c.toggleCheck(t.id);
    final back = AppState.fromJsonString(c.state.toJsonString());
    expect(back.tasks.single.check, isTrue);
    expect(back.checks, {'2026-12-07': {t.id: 540}});
    expect(TaskItem.fromJson({'id': 'x', 'title': 'x', 'category': 'study', 'targetMinutes': 30}).check, isFalse);
  });

  test('시간 재기와 체크를 서로 바꿀 수 있고, 재는 중에는 못 바꾼다', () async {
    final t = await timed(30);
    await c.start(t.id);
    await c.updateTask(t.id, check: true);
    expect(t.check, isFalse);
    now = now.add(const Duration(minutes: 10));
    await c.stop();
    await c.updateTask(t.id, check: true);
    expect((t.check, t.targetMinutes, c.taskDoneToday(t.id)), (true, 0, false));
    await c.updateTask(t.id, check: false, targetMinutes: 20);
    expect((t.check, t.targetMinutes), (false, 20));
  });

  testWidgets('편집에서 체크만 하는 할 일을 만들고 체크하면 날짜 창에 보인다', (t) async {
    t.view.physicalSize = const Size(375, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: haruTheme(), home: TasksScreen(controller: c, pushed: true)));
    await t.tap(find.byKey(const Key('addTask')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('taskTitle')), '약 먹기');
    await t.tap(find.byKey(const Key('modeCheck')));
    await t.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    await t.tap(find.byKey(const Key('saveTask')));
    await t.pumpAndSettle();
    final task = c.state.tasks.single;
    expect(task.check, isTrue);
    await t.tap(find.byKey(Key('check-${task.id}')));
    await t.pump(const Duration(milliseconds: 300));
    expect(c.checkedToday(task.id), isTrue);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (x) => Column(children: [
              TextButton(onPressed: () => showDaySheet(x, c, DateTime(2026, 12, 7)), child: const Text('d')),
              TextButton(onPressed: () => showForgotRecord(x, c), child: const Text('f')),
            ])))));
    await t.tap(find.text('d'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(Key('dayCheck-${task.id}')), findsOneWidget);
    await t.tapAt(const Offset(5, 5));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    // 시간 기록 추가에서는 고를 수 없다.
    await t.tap(find.text('f'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(Key('forgotTask-${task.id}')), findsNothing);
    expect(t.widget<FilledButton>(find.byKey(const Key('forgotSave'))).onPressed, isNull);
    await t.pumpWidget(const SizedBox());
  });
}
