import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/widgets/check_toggle.dart';
import 'package:haru_sprout/ui/widgets/day_clock.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 폰처럼 저장에 한두 장면 걸리는 저장소.
class _SlowStorage extends MemoryStorage {
  @override
  Future<void> save(AppState state) => Future.delayed(const Duration(milliseconds: 40), () => saved = state);
}

/// A 다음에 B를 하면 창이 사라지거나 예전 상태가 남던 것들(1-2 사용자: 비슷한 버그를 찾아 고치기).
void main() {
  setUpAll(() => initializeDateFormatting('ko'));
  late DateTime now;
  late MemoryStorage store;

  Future<AppController> fresh({int target = 30, DateTime? at, MemoryStorage? storage}) async {
    now = at ?? DateTime(2026, 12, 7, 14);
    store = storage ?? MemoryStorage();
    final c = AppController(storage: store, clock: () => now);
    await c.load();
    await c.onboard(goal: '', species: Species.rabbit, petName: '보리', firstTasks: [('영어', TaskCategory.study, target)]);
    await c.markEntered();
    await c.setTutorialDone(true);
    return c;
  }

  Future<void> open(WidgetTester tester, AppController c) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await tester.pump();
  }

  Future<void> wait(WidgetTester tester, [int ms = 1500]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> record(AppController c, int m) async {
    await c.start(c.state.tasks.first.id);
    now = now.add(Duration(minutes: m));
    await c.stop();
  }

  testWidgets('저장이 느린 폰에서도 기록을 끝내면 보상 창이 뜬다', (tester) async {
    late AppController c;
    await tester.runAsync(() async => c = await fresh(storage: _SlowStorage()));
    await tester.runAsync(() => c.start(c.state.tasks.single.id));
    now = now.add(const Duration(minutes: 10));
    await open(tester, c);
    await tester.tap(find.byKey(const Key('stopButton')));
    await wait(tester);
    expect(find.byKey(const Key('rewardOk')), findsOneWidget);
  });

  testWidgets('기록을 끝내며 자라면 진화 장면 다음에 보상 창이 뜬다', (tester) async {
    final c = await fresh();
    c.state.sunshine = c.state.species!.thresholds[1] - 1;
    await c.start(c.state.tasks.single.id);
    now = now.add(const Duration(minutes: 10));
    await open(tester, c);
    await tester.tap(find.byKey(const Key('stopButton')));
    await wait(tester, 9000);
    expect(find.byKey(const Key('rewardOk')), findsNothing);
    await tester.tapAt(const Offset(195, 400));
    await wait(tester, 9000);
    if (find.byKey(const Key('rewardOk')).evaluate().isEmpty) await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
    await wait(tester, 2000);
    expect(find.byKey(const Key('rewardOk')), findsOneWidget);
  });

  testWidgets("기록 화면에서 '다 했어요'로 끝내도 받은 보너스를 알려 준다", (tester) async {
    final c = await fresh();
    await c.start(c.state.tasks.single.id);
    now = now.add(const Duration(minutes: 20));
    await open(tester, c);
    await tester.tap(find.byKey(const Key('doneEarlyButton')));
    await wait(tester, 500);
    await tester.tap(find.byKey(const Key('confirmDoneEarly')));
    await wait(tester);
    await tester.tap(find.byKey(const Key('rewardOk')));
    await wait(tester, 800);
    expect(find.textContaining('목표 보너스 씨앗 4'), findsOneWidget);
  });

  testWidgets('쉬어 가며 12시간 넘게 써도 기록 화면 시간이 0이 되지 않는다', (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 7, 8));
    await c.start(c.state.tasks.single.id);
    for (var i = 0; i < 6; i++) {
      now = now.add(const Duration(minutes: 25));
      await c.pauseActive();
      now = now.add(const Duration(minutes: 100));
      await c.resumeActive();
    }
    now = now.add(const Duration(minutes: 10));
    expect(c.activeForgotten, isFalse);
    expect(c.activeElapsed.inMinutes, 160);
    // 저장했다 다시 열어도 같다.
    final again = AppController(storage: MemoryStorage()..saved = AppState.fromJsonString(c.state.toJsonString()), clock: () => now);
    await again.load();
    expect(again.activeForgotten, isFalse);
    now = now.add(const Duration(hours: 12));
    expect(again.activeForgotten, isTrue);
  });

  testWidgets('상점에 둔 채 잊은 기록은 돌아오면 얼마나 했는지 묻는다', (tester) async {
    final c = await fresh();
    await open(tester, c);
    await c.start(c.state.tasks.single.id);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.storefront_outlined));
    await wait(tester, 300);
    expect(find.byKey(const Key('activeBar')), findsOneWidget);
    await c.pauseActive();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('영어 쉬는 중'), findsOneWidget);
    await c.resumeActive();
    now = now.add(const Duration(hours: 50));
    await wait(tester, 4000);
    expect(find.byKey(const Key('checkIn')), findsOneWidget);
  });

  testWidgets('켜 둔 홈은 시간이 지나면 시계와 마감 단추가 따라 바뀐다', (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 7, 17, 30));
    await record(c, 20);
    await open(tester, c);
    final before = tester.widget<DayClock>(find.byType(DayClock)).nowHour;
    expect(find.widgetWithText(FilledButton, '하루 마감'), findsNothing);
    now = DateTime(2026, 12, 7, 19);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(tester.widget<DayClock>(find.byType(DayClock)).nowHour, isNot(before));
    expect(find.widgetWithText(FilledButton, '하루 마감'), findsOneWidget);
  });

  testWidgets('다른 창이 떠 있을 때 날이 바뀌면, 창을 닫은 뒤 지난 도장을 알린다', (tester) async {
    final c = await fresh();
    await record(c, 20);
    await open(tester, c);
    await tester.tap(find.text('편집'));
    await wait(tester, 600);
    now = DateTime(2026, 12, 8, 9);
    c.checkDayChange();
    await wait(tester, 1000);
    expect(find.byKey(const Key('streakCard')), findsNothing);
    Navigator.of(tester.element(find.byType(TasksScreen))).pop();
    await wait(tester, 3000);
    expect(find.byKey(const Key('streakCard')), findsOneWidget);
  });

  testWidgets('지난 도장 알림과 특별한 날 선물이 겹치지 않는다', (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 24, 14));
    await record(c, 20);
    c.state.sunshine = 1000;
    now = DateTime(2026, 12, 25, 9);
    expect(c.eventGiftReady, isTrue);
    await c.stampMissedDays().then((r) => c.autoStamped = r);
    await open(tester, c);
    await wait(tester, 2500);
    expect(find.byKey(const Key('streakCard')), findsOneWidget);
    expect(c.eventGiftReady, isTrue);
    await tester.tap(find.byKey(const Key('stampOk')));
    await wait(tester, 2000);
    expect(find.byKey(const Key('streakCard')), findsNothing);
    expect(c.eventGiftReady, isFalse);
  });

  testWidgets('마감 창을 연 채 새벽 4시가 지나도 일기는 연 날에 남는다', (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 8, 3, 20));
    await record(c, 20);
    await open(tester, c);
    await tester.tap(find.text('하루 마감'));
    await wait(tester, 600);
    await tester.enterText(find.byKey(const Key('closeNote')), '늦게까지 했다');
    now = DateTime(2026, 12, 8, 4, 1);
    await tester.tap(find.byKey(const Key('stampButton')));
    await wait(tester, 3000);
    expect(c.noteOn('2026-12-07'), '늦게까지 했다');
    expect(c.noteOn('2026-12-08'), '');
    expect(c.state.stamps, {'2026-12-07'});
    expect(find.byKey(const Key('streakCard')), findsOneWidget);
  });

  testWidgets('도장 찍기를 빠르게 두 번 눌러도 홈이 그대로 있다', (tester) async {
    late AppController c;
    await tester.runAsync(() async {
      c = await fresh(at: DateTime(2026, 12, 7, 19), storage: _SlowStorage());
      await record(c, 20);
    });
    await open(tester, c);
    await tester.tap(find.text('하루 마감'));
    await wait(tester, 600);
    await tester.tap(find.byKey(const Key('stampButton')));
    await tester.pump(const Duration(milliseconds: 5));
    await tester.tap(find.byKey(const Key('stampButton')), warnIfMissed: false);
    await wait(tester, 3000);
    expect(find.byKey(const Key('streakCard')), findsOneWidget);
    expect(find.byType(MainShell), findsOneWidget);
  });

  testWidgets("'다 했어요'로 모두 끝낸 날 마감 창에 '오늘은 다 못 했어요'가 없다", (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 7, 19));
    await record(c, 10);
    await c.markDoneEarly(c.state.tasks.single.id);
    await c.closeDay();
    await open(tester, c);
    await tester.tap(find.text('마감 완료 ✓'));
    await wait(tester, 600);
    expect(find.text('오늘은 다 못 했어요'), findsNothing);
    expect(find.textContaining('30분 ✓'), findsOneWidget);
  });

  testWidgets("체크를 바로 풀면 '모두 체크했어요' 알림도 거둔다", (tester) async {
    final c = await fresh();
    final id = c.state.tasks.single.id;
    await c.updateTask(id, check: true);
    await open(tester, c);
    await tester.tap(find.byKey(Key('taskChip-$id')));
    await wait(tester, 500);
    expect(find.byType(SnackBar), findsOneWidget);
    toggleTaskCheck(tester.element(find.byKey(Key('taskChip-$id'))), c, c.state.tasks.single);
    await wait(tester, 800);
    expect(c.checkedToday(id), isFalse);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byKey(Key('taskChip-$id')));
    await wait(tester, 500);
    await tester.tap(find.text('되돌리기'));
    await wait(tester, 800);
    expect(c.checkedToday(id), isFalse);
    expect(find.byType(SnackBar), findsNothing);
  });

  test('새벽 4시를 넘겨 이어 한 기록도 할 일을 고칠 수 있다', () async {
    final c = await fresh(at: DateTime(2026, 12, 8, 3, 30));
    await c.addTask('운동', TaskCategory.exercise, 30);
    await record(c, 60);
    final s = c.state.sessions.single;
    final (_, err) = await c.editSession(s, c.state.tasks.last.id, s.start, s.end);
    expect(err, isNull);
    expect(c.state.sessions.single.taskId, c.state.tasks.last.id);
    expect(c.recordTimeError(s.start.subtract(const Duration(minutes: 5)), s.end, ignore: s), isNotNull);
  });

  testWidgets('몇 초 간격으로 이어 한 기록을 고칠 때 겹친다고 하지 않는다', (tester) async {
    final c = await fresh(at: DateTime(2026, 12, 7, 14));
    await record(c, 10);
    now = now.add(const Duration(seconds: 2));
    await c.start(c.state.tasks.single.id);
    now = now.add(const Duration(minutes: 5));
    await c.pauseActive();
    now = now.add(const Duration(seconds: 40));
    await c.resumeActive();
    now = now.add(const Duration(minutes: 5));
    await c.stop();
    await open(tester, c);
    await tester.tap(find.byKey(const Key('todayRecTitle')));
    await wait(tester, 600);
    await tester.tap(find.byKey(Key('todayRec-${c.state.sessions.last.start.millisecondsSinceEpoch}')));
    await wait(tester, 600);
    expect(find.byKey(const Key('forgotError')), findsNothing);
  });

}
