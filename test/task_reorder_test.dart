import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('할 일 카드를 꾹 눌러 끌면 순서가 바뀐다', (tester) async {
    await initializeDateFormatting('ko');
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 21, 9));
    await c.load();
    await c.onboard(goal: '공부', species: Species.sprout, petName: '');
    final ids = c.state.tasks.map((t) => t.id).toList();
    expect(ids.length, greaterThanOrEqualTo(2));
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: TasksScreen(controller: c, pushed: true)));
    await tester.pump();
    final first = find.text(c.state.tasks.first.title);
    final g = await tester.startGesture(tester.getCenter(first));
    await tester.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(c.state.tasks.map((t) => t.id).toList(), [ids[1], ids[0], ...ids.skip(2)]);
  });
  for (final size in const [Size(375, 667), Size(393, 852), Size(430, 932), Size(360, 780)])
  for (final hour in [0, 6, 9, 12, 15, 18, 21])
  for (final grown in [false, true])
  testWidgets('첫 화면에 할 일 시작 단추가 보이고 눌린다 (${size.width.toInt()}x${size.height.toInt()} $hour시${grown ? ' 다 자람' : ''})', (tester) async {
    // 12-22 사용자: 시계 아래 시작 단추는 뺌 → 할 일 칸의 ▶가 첫 화면에 있어야 한다.
    await initializeDateFormatting('ko');
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 21, hour));
    await c.load();
    await c.onboard(goal: '공부', species: Species.sprout, petName: '');
    c.state.tutorialDone = true;
    if (grown) c.state.sunshine = 999999; // 다 자라면 진화 막대가 없고 집이 커진다
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await tester.pump(const Duration(seconds: 5));
    final first = c.tasksToday.first.id;
    final btn = find.byKey(Key('taskChip-$first'));
    expect(btn.hitTestable(), findsOneWidget);
    await tester.tap(btn.hitTestable());
    await tester.pump();
    expect(c.state.active, isNotNull);
  });
}
