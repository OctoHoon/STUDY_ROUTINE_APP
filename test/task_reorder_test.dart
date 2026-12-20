import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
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
}
