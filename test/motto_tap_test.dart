import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';

void main() {
  testWidgets('거실 벽 다짐 액자를 누르면 다짐을 고칠 수 있다', (tester) async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.cat, petName: '구름');
    await c.setTutorialDone(true);
    await c.markEntered();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('구름네 집'), findsOneWidget);
    final frame = find.byKey(const Key('mottoFrame-h6-motto'));
    expect(frame, findsOneWidget);
    await tester.tap(frame, warnIfMissed: true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('다짐 바꾸기'), findsOneWidget);
  });
}
