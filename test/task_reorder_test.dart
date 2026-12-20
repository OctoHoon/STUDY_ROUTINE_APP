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
  testWidgets('홈 시계 아래 시작 단추를 누르면 기록이 시작된다(작은 폰)', (tester) async {
    await initializeDateFormatting('ko');
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 21, 9));
    await c.load();
    await c.onboard(goal: '공부', species: Species.sprout, petName: '');
    c.state.tutorialDone = true;
    tester.view.physicalSize = const Size(750, 1334);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await tester.pump(const Duration(seconds: 5));
    final btn = find.byKey(const Key('quickStart'));
    await tester.dragUntilVisible(btn, find.byType(Scrollable).first, const Offset(0, -100));
    await tester.pump();
    // 단추 가운데를 누르면 시작돼야 한다(예전엔 Align 밖으로 넘친 부분이라 안 눌렸다).
    final r = tester.getRect(btn);
    await tester.tapAt(r.center);
    await tester.pump();
    expect(c.state.active, isNotNull);
  });
}
