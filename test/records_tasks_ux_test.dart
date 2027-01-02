import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/rules.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/keep_words.dart';
import 'package:haru_sprout/ui/screens/records_screen.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/theme.dart';
import 'package:haru_sprout/ui/widgets/pet_stamp.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 1-1 사용자 "기록·할 일 화면 개선, '지운 할 일'이 왜 필요한가"로 고친 것들.
void main() {
  late AppController c;
  var now = DateTime(2026, 12, 7, 14);

  SessionRecord rec(String id, DateTime start, int m) =>
      SessionRecord(taskId: id, start: start, end: start.add(Duration(minutes: m)), creditedMinutes: m, seeds: m);

  setUp(() async {
    await initializeDateFormatting('ko');
    now = DateTime(2026, 12, 7, 14);
    c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '공부', species: Species.sprout, petName: '');
    c.state.tutorialDone = true;
    c.state.entered = true;
    for (final t in [...c.state.tasks]) {
      await c.removeTask(t.id);
    }
    await c.addTask('영어', TaskCategory.study, 60);
    await c.addTask('기타', TaskCategory.hobby, 30, days: 1 << 2); // 수요일만(오늘은 월요일)
  });

  Future<void> show(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(393, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: haruTheme(), home: w));
    await t.pump();
  }

  test('지웠다 같은 이름으로 다시 만들면 쌓은 기록을 잇고, 되돌리면 제자리로 온다', () async {
    final a = c.state.tasks.first;
    c.state.sessions.add(rec(a.id, DateTime(2026, 12, 6, 9), 40));
    await c.removeTask(a.id);
    expect(c.state.retired.single.id, a.id);
    await c.restoreTask(a, 0);
    expect((c.state.tasks.first.id, c.state.retired.length), (a.id, 0));
    await c.removeTask(a.id);
    await c.addTask(' 영어 ', TaskCategory.study, 20);
    expect((c.state.tasks.last.id, c.state.tasks.last.targetMinutes), (a.id, 20));
    expect(c.taskTotal(a.id), (40, 1));
    // 분류가 다르면 다른 할 일이다(지난 기록의 분류가 바뀌지 않게).
    await c.removeTask(a.id);
    await c.addTask('영어', TaskCategory.hobby, 20);
    expect(c.state.tasks.last.id, isNot(a.id));
    expect(AppState.fromJsonString(c.state.toJsonString()).retired.single.category, TaskCategory.study);
  });

  testWidgets('기록 화면에 \'지운 할 일\'이 없고, 체크한 할 일과 할 일 달력이 보인다', (t) async {
    final a = c.state.tasks.first;
    await c.addTask('비타민', TaskCategory.life, 0, check: true);
    c.state.sessions
      ..add(rec('이름을 모르는 옛 할 일', DateTime(2026, 12, 2, 9), 90))
      ..add(rec(a.id, DateTime(2026, 12, 3, 9), 40))
      ..add(rec(a.id, DateTime(2026, 12, 4, 9), 30))
      ..add(rec(a.id, DateTime(2026, 11, 20, 9), 20));
    c.state.checks['2026-12-04'] = {c.state.tasks.last.id: 600};
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    expect(find.textContaining('지운 할 일'), findsNothing);
    expect(find.byKey(const Key('monthTask-비타민')), findsOneWidget);
    expect(find.text('2일 · 1시간 10분'), findsOneWidget);
    // 달 합계에는 이름 모르는 기록도 들어 있다.
    expect(find.descendant(of: find.byKey(const Key('monthSummary')), matching: find.text('2시간 40분')), findsOneWidget);
    await t.tap(find.byKey(const Key('monthTask-영어')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('taskCalTotal'))).data, '지금까지 1시간 30분 · 3일');
    await t.tap(find.byKey(const Key('taskCalPrev')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('taskCalMonth'))).data, '20분 · 1일');
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    // 지난달에는 지난달 제목, 최근 7일은 없다. 달 이름을 누르면 돌아온다.
    await t.tap(find.byKey(const Key('prevMonth')));
    await t.pumpAndSettle();
    expect(find.text('11월에 한 일'), findsOneWidget);
    expect(find.byKey(const Key('weekSummary')), findsNothing);
    await t.tap(find.byKey(const Key('monthTitle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('weekSummary')), findsOneWidget);
  });

  testWidgets('날짜 창에서 앞뒤 날로 넘기면 쓰던 일기가 그날에 남는다', (t) async {
    c.state.sessions
      ..add(rec('모름', DateTime(2026, 12, 5, 9), 30))
      ..add(rec(c.state.tasks.first.id, DateTime(2026, 12, 6, 9), 30));
    await show(t, Scaffold(body: Builder(builder: (x) => TextButton(onPressed: () => showDaySheet(x, c, DateTime(2026, 12, 6)), child: const Text('열기')))));
    await t.tap(find.text('열기'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byKey(const Key('noteField')), '여섯째 날');
    await t.tap(find.byKey(const Key('prevDay')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('12월 5일 토요일'), findsOneWidget);
    expect(find.text('기록'), findsOneWidget);
    expect((c.noteOn('2026-12-06'), c.noteOn('2026-12-05')), ('여섯째 날', ''));
    await t.tap(find.byKey(const Key('nextDay')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('여섯째 날'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('밀어서 지우면 묻지 않고 지우고, 되돌리기를 누르면 제자리로', (t) async {
    final ids = [for (final x in c.state.tasks) x.id];
    await show(t, TasksScreen(controller: c, pushed: true));
    expect(t.widget<Text>(find.byKey(const Key('tasksSummary'))).data, '오늘 할 일 1개 · 모두 1시간');
    expect(find.textContaining('오늘은 쉬어요'), findsOneWidget);
    await t.drag(find.byKey(Key('edit-${ids.first}')), const Offset(-380, 0));
    await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 3));
    expect(c.state.tasks.map((x) => x.id), [ids.last]);
    await t.tap(find.text('되돌리기'));
    await t.pumpAndSettle();
    expect(c.state.tasks.map((x) => x.id), ids);
  });

  testWidgets('손잡이를 끌면 바로 순서가 바뀐다', (t) async {
    final ids = [for (final x in c.state.tasks) x.id];
    await show(t, TasksScreen(controller: c, pushed: true));
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('dragHandle')).first));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 16));
      await t.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(c.state.tasks.map((x) => x.id), ids.reversed);
  });

  testWidgets('고치다 바깥을 눌러 닫으면 저장할 기회를 준다', (t) async {
    final a = c.state.tasks.first;
    await show(t, TasksScreen(controller: c, pushed: true));
    await t.tap(find.byKey(Key('edit-${a.id}')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('taskTitle')), '영어 회화');
    await t.tap(find.byKey(const Key('daysPreset-31')));
    await t.pump();
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    expect(a.title, '영어');
    await t.tap(find.text('저장'));
    await t.pumpAndSettle();
    expect((a.title, a.days), ('영어 회화', 31));
  });

  testWidgets('기록으로 넘기면 집이 접히고 오늘로 오면 다시 펴진다', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(HaruApp(controller: c));
    await t.pump(const Duration(seconds: 1));
    double top() => t.getTopLeft(find.byKey(const Key('page-1'))).dy;
    final open = top();
    expect(open, greaterThan(200));
    await t.tap(find.byKey(const Key('page-1')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(top(), lessThan(30));
    await t.tap(find.byKey(const Key('page-0')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(top(), open);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('최근 7일: 덜 했을 때 빼기로 말하지 않고, 더 했을 때만 알린다. 막대를 누르면 그날이 열린다', (t) async {
    final a = c.state.tasks.first.id;
    c.state.sessions
      ..add(rec(a, DateTime(2026, 11, 28, 9), 120))
      ..add(rec(a, DateTime(2026, 12, 5, 9), 50));
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    String line() => t.widget<Text>(find.byKey(const Key('weekLine'))).data!.replaceAll('\u2060', '');
    expect(line(), contains('학습에 제일 공들였네'));
    expect(find.textContaining('-1시간'), findsNothing);
    await t.ensureVisible(find.byKey(const Key('weekBar-2026-12-05')));
    await t.tap(find.byKey(const Key('weekBar-2026-12-05')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('12월 5일 토요일'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    c.state.sessions.add(rec(a, DateTime(2026, 12, 6, 9), 130));
    // 쓴 지 두 주가 안 됐으면 그 전 7일이 반쪽이라 견주지 않는다.
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    expect(line(), isNot(contains('더 했어')));
    await t.pumpWidget(const SizedBox());
    c.state.sessions.add(rec(a, DateTime(2026, 11, 20, 9), 5));
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    expect(line(), contains('1시간 더 했어'));
  });

  testWidgets('기록이 없는 주에는 펫의 말만, 그달 일기는 새것부터 세 줄과 더 보기', (t) async {
    for (var d = 1; d <= 5; d++) {
      c.state.notes['2026-12-0$d'] = '일기$d';
    }
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    expect(find.byKey(const Key('weekTotal')), findsNothing);
    expect(find.byKey(const Key('weekLine')), findsOneWidget);
    expect((find.text(keepWords('일기5')).evaluate().length, find.text(keepWords('일기2')).evaluate().length), (1, 0));
    await t.tap(find.text('2개 더 보기'));
    await t.pump();
    expect(find.text(keepWords('일기1')), findsOneWidget);
  });

  // ---------- 1-2 버그 찾기 ----------
  test('일기와 펫 이름은 눈에 보이는 글자로 세어 이모지가 깨지거나 사라지지 않는다', () async {
    final long = '👨‍👩‍👧' * 100;
    await c.setNote('2026-12-07', long);
    expect(c.noteOn('2026-12-07'), long);
    await c.renamePet('가${'😀' * 30}');
    expect(c.state.petName, '가${'😀' * (Rules.maxPetNameChars - 1)}');
  });

  testWidgets('밀어 지우는 사이 다른 할 일을 끌어도 목록이 깨지지 않는다', (t) async {
    await c.addTask('책', TaskCategory.study, 20);
    await show(t, TasksScreen(controller: c, pushed: true));
    final ids = [for (final x in c.state.tasks) x.id];
    final handle = t.getCenter(find.byKey(const Key('dragHandle')).last);
    await t.drag(find.byKey(Key('edit-${ids.first}')), const Offset(-380, 0));
    final g = await t.startGesture(handle);
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, -6));
      await t.pump(const Duration(milliseconds: 30));
      expect(t.takeException(), isNull);
    }
    await g.up();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    // 잡고 있는 동안 기다렸다가 손을 떼면 지워진다.
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect({for (final x in c.state.tasks) x.id}, {...ids.skip(1)});
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('고치기 창의 누적과 할 일 달력의 합이 같다', (t) async {
    final a = c.state.tasks.first;
    c.state.sessions.add(rec(a.id, DateTime(2026, 12, 3, 9), 40));
    await c.removeTask(a.id);
    await c.addTask('영어', TaskCategory.hobby, 20);
    c.state.sessions.add(rec(c.state.tasks.last.id, DateTime(2026, 12, 4, 9), 20));
    await show(t, TasksScreen(controller: c, pushed: true));
    await t.tap(find.byKey(Key('edit-${c.state.tasks.last.id}')));
    await t.pumpAndSettle();
    expect(find.textContaining('지금까지 모두 1시간 · 2일'), findsOneWidget);
  });

  testWidgets('날짜 창은 다음 달 끝까지 넘길 수 있고, 이름 모르는 체크가 여럿이어도 열린다', (t) async {
    c.state.checks['2026-12-06'] = {'모름1': 5, '모름2': 6};
    await show(t, Scaffold(body: Builder(builder: (x) => TextButton(onPressed: () => showDaySheet(x, c, DateTime(2026, 12, 6)), child: const Text('열기')))));
    await t.tap(find.text('열기'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    bool canNext() => t.widget<IconButton>(find.byKey(const Key('nextDay'))).onPressed != null;
    for (var i = 0; i < 56; i++) {
      expect(canNext(), isTrue);
      await t.tap(find.byKey(const Key('nextDay')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(find.textContaining('1월 31일'), findsOneWidget);
    expect(canNext(), isFalse);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('오늘 할 일이 모두 쉬는 날이면 0개라고 하지 않는다', (t) async {
    await c.removeTask(c.state.tasks.first.id);
    await show(t, TasksScreen(controller: c, pushed: true));
    expect(t.widget<Text>(find.byKey(const Key('tasksSummary'))).data, '오늘은 할 일이 없는 날이에요');
  });

  testWidgets('화면 읽어 주기에서도 최근 7일 막대를 누를 수 있다', (t) async {
    final h = t.ensureSemantics();
    c.state.sessions.add(rec(c.state.tasks.first.id, DateTime(2026, 12, 5, 9), 50));
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    expect(t.getSemantics(find.bySemanticsLabel('12월 5일, 50분').last), isSemantics(hasTapAction: true, isButton: true));
    h.dispose();
  });

  testWidgets('큰 글씨에서도 달력 날짜가 도장에 가리지 않고 한 일 이름이 잘리지 않는다', (t) async {
    final a = c.state.tasks.first;
    c.state.sessions.add(rec(a.id, DateTime(2026, 12, 3, 9), 100));
    c.state.stamps.add('2026-12-03');
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await show(t, Scaffold(body: RecordsScreen(controller: c)));
    final cell = find.byKey(const Key('day-2026-12-03'));
    final num = t.getRect(find.descendant(of: cell, matching: find.text('3')));
    final stamp = t.getRect(find.descendant(of: cell, matching: find.byType(PetStamp)));
    expect(num.bottom, lessThanOrEqualTo(stamp.top + 5)); // 기울인 도장의 네모 귀퉁이만큼은 겹쳐도 된다.
    final name = t.getRect(find.descendant(of: find.byKey(const Key('monthTask-영어')), matching: find.text('영어')));
    expect(t.getRect(find.text('1일 · 1시간 40분')).top, greaterThanOrEqualTo(name.bottom));
  });
}
