import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/widgets/tutorial.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 첫 화면 둘째 쪽: 첫 할 일을 직접 고른다(12-30 사용자 결정).
void main() {
  Future<AppController> open(WidgetTester t, {Size size = const Size(390, 844), double text = 1}) async {
    await initializeDateFormatting();
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10));
    await c.load();
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(HaruApp(controller: c));
    await t.pump(const Duration(milliseconds: 300));
    await t.enterText(find.byKey(const Key('goalField')), '합격하기');
    await t.pump();
    final next = find.byKey(const Key('onboardNext'));
    if (next.evaluate().isEmpty) await t.dragUntilVisible(next, find.byType(ListView), const Offset(0, -150));
    await t.ensureVisible(next);
    await t.pump();
    await t.tap(next);
    await t.pump(const Duration(milliseconds: 300));
    return c;
  }

  bool canStart(WidgetTester t) => t.widget<FilledButton>(find.byKey(const Key('startButton'))).onPressed != null;

  testWidgets('고른 할 일만 고른 시간으로 만들어진다', (t) async {
    final c = await open(t);
    expect(canStart(t), isFalse);
    await t.tap(find.byKey(const Key('taskIdea-1')));
    await t.tap(find.byKey(const Key('taskIdea-2')));
    await t.pump();
    // 다시 누르면 빠진다.
    await t.tap(find.text('운동하기'));
    await t.pump();
    await t.tap(find.descendant(of: find.byKey(const Key('taskIdea-1')), matching: find.byIcon(Icons.add)));
    await t.pump();
    // 뒤로 갔다 와도 고른 것이 남는다.
    await t.tap(find.byKey(const Key('onboardBack')));
    await t.pump();
    expect(find.text('합격하기'), findsWidgets);
    await t.ensureVisible(find.byKey(const Key('onboardNext')));
    await t.pump();
    await t.tap(find.byKey(const Key('onboardNext')));
    await t.pump();
    await t.tap(find.byKey(const Key('startButton')));
    await t.pump();
    expect([for (final x in c.state.tasks) (x.title, x.category, x.targetMinutes)], [('책 읽기', TaskCategory.study, 40)]);
    expect(c.state.onboarded, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('직접 만든 할 일로 시작하고, 나중에 정해도 된다', (t) async {
    final c = await open(t);
    await t.ensureVisible(find.byKey(const Key('ownTaskAdd')));
    await t.tap(find.byKey(const Key('ownTaskAdd')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('taskTitle')), '약 먹기');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('saveTask')));
    await t.tap(find.byKey(const Key('saveTask')));
    await t.pumpAndSettle();
    expect(find.text('약 먹기'), findsOneWidget);
    // 체크만 하는 할 일로 바꾸면 시간 단추와 '하루 목표 0분'이 없다.
    await c.updateTask(c.state.tasks.single.id, targetMinutes: 0, check: true);
    await t.pump();
    expect(find.text('체크만 하기'), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsNothing);
    expect(find.byKey(const Key('firstTotal')), findsNothing);
    expect(canStart(t), isTrue);
    expect(find.byKey(const Key('tasksLater')), findsNothing);
    await t.tap(find.text('약 먹기'));
    await t.pump();
    expect(c.state.tasks, isEmpty);
    await t.tap(find.byKey(const Key('tasksLater')));
    await t.pump();
    expect(c.state.onboarded, isTrue);
    expect(c.state.tasks, isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('작은 폰에서 글자를 두 배로 키워도 넘치지 않는다', (t) async {
    await open(t, size: const Size(320, 568), text: 2);
    await t.dragUntilVisible(find.byKey(const Key('taskIdea-0')), find.byType(ListView), const Offset(0, -80));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('taskIdea-0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('taskIdea-0')));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(canStart(t), isTrue);
    await t.pumpWidget(const SizedBox());
  });

  test('첫 안내는 네 장', () => expect(tutorialSteps('콩이').length, 4));
}
