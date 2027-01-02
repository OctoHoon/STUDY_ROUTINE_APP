import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/records_screen.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/theme.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 석 달 쓴 기록으로 기록·할 일 화면을 아무 데나 누르고 밀고 끌어 본다(1-2 버그 찾기에서 만든 것).
/// 화면이 넘치거나 오류가 나면 실패한다. 판 번호는 1-2에 실제로 버그가 나온 것과 고르게 섞은 것.
/// 더 많이 돌리려면 아래 목록을 늘린다(예: List.generate(60, (i) => i)).
void main() {
  for (final seed in [3, 5, 12, 16, 19, 34, 47, 48]) {
    testWidgets('마구 누르기 $seed', (t) async {
      await initializeDateFormatting('ko');
      await initializeDateFormatting('en');
      final r = Random(seed);
      var now = DateTime(2026, 1 + r.nextInt(12), 1 + r.nextInt(28), r.nextInt(24), r.nextInt(60));
      final c = AppController(storage: MemoryStorage(), clock: () => now);
      await c.load();
      await c.onboard(goal: '공부', species: Species.values[r.nextInt(Species.values.length)], petName: '콩이');
      c.state.tutorialDone = true;
      c.state.entered = true;
      if (seed % 4 == 3) await c.setLang('en');
      for (var i = 0; i < 9; i++) {
        await c.addTask(['a', '아주 긴 할 일 이름 열두', '🏃‍♀️🏃‍♀️', 'x y'][r.nextInt(4)], TaskCategory.values[r.nextInt(4)],
            10 + 5 * r.nextInt(40), days: 1 + r.nextInt(127), check: r.nextInt(3) == 0);
      }
      final ids = [for (final x in c.state.tasks) x.id, '모르는 할 일'];
      for (var d = 1; d < 90; d++) {
        final day = addDays(now, -d);
        for (var i = 0; i < r.nextInt(4); i++) {
          final s = DateTime(day.year, day.month, day.day, 5 + i * 5, r.nextInt(60));
          final m = r.nextInt(200);
          c.state.sessions.add(SessionRecord(
              taskId: ids[r.nextInt(ids.length)], start: s, end: s.add(Duration(minutes: m)), creditedMinutes: m < 5 ? 0 : m, seeds: m));
        }
        final k = dayKey(day);
        if (r.nextInt(3) > 0) c.state.stamps.add(k);
        if (r.nextInt(5) == 0) c.state.vacations.add(k);
        if (r.nextInt(3) == 0) c.state.notes[k] = '일기 😀 $d' * (1 + r.nextInt(8));
        if (r.nextInt(3) == 0) c.state.checks[k] = {ids[r.nextInt(ids.length)]: r.nextInt(1440), '모름1': 5, '모름2': 6};
      }
      final size = [const Size(320, 568), const Size(393, 852), const Size(430, 932)][seed % 3];
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = [1.0, 1.3, 2.0][r.nextInt(3)];
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await t.pumpWidget(MaterialApp(
        theme: haruTheme(),
        home: ListenableBuilder(
          listenable: c,
          builder: (_, _) => seed.isEven ? Scaffold(body: RecordsScreen(controller: c)) : TasksScreen(controller: c, pushed: true),
        ),
      ));
      for (var i = 0; i < 120; i++) {
        final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
        switch (r.nextInt(8)) {
          case 0 || 1 || 2 || 3:
            await t.tapAt(p);
          case 4:
            await t.flingFrom(p, Offset(0, r.nextBool() ? -300 : 300), 900);
          case 5:
            await t.dragFrom(p, Offset(r.nextBool() ? -400 : 200, 0));
          case 6:
            final g = await t.startGesture(p);
            await t.pump(const Duration(milliseconds: 600));
            await g.moveBy(const Offset(0, 120));
            await t.pump(const Duration(milliseconds: 50));
            await g.up();
          case 7:
            if (find.byType(EditableText).evaluate().isNotEmpty) {
              t.testTextInput.enterText(['', '새 이름', '긴 일기' * 20, '😀😀😀'][r.nextInt(4)]);
            }
            if (r.nextInt(6) == 0) {
              now = now.add(Duration(hours: r.nextInt(30)));
              c.checkDayChange();
            }
        }
        await t.pump(const Duration(milliseconds: 60));
        await t.pump(const Duration(milliseconds: 500));
        final e = t.takeException();
        if (e != null) fail('$i번째 $p: $e');
        if (c.state.active != null) await c.cancelActive();
      }
      // 이렇게 만든 상태도 저장했다 다시 읽을 수 있다.
      expect(AppState.fromJsonString(c.state.toJsonString()).tasks.length, c.state.tasks.length);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 8));
    });
  }
}
