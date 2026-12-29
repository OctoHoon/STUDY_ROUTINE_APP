import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/day_close_sheet.dart';
import 'package:haru_sprout/ui/screens/missed_stamps.dart';
import 'package:haru_sprout/ui/screens/records_screen.dart';
import 'package:haru_sprout/ui/screens/reward_dialog.dart';
import 'package:haru_sprout/ui/screens/tasks_screen.dart';
import 'package:haru_sprout/ui/screens/timer_screen.dart';
import 'package:haru_sprout/ui/theme.dart';
import 'package:haru_sprout/ui/widgets/check_in.dart';
import 'package:haru_sprout/ui/widgets/done_early.dart';
import 'package:haru_sprout/ui/widgets/forgot_record.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 작은 폰에서 글자를 두 배로 키워도 기록·마감 창이 넘치지 않고, 단추를 누를 수 있다.
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    // 시험용 네모 글꼴은 실제보다 훨씬 넓어서 앱 글꼴로 잰다.
    final font = File('assets/fonts/GowunDodum-Regular.ttf').readAsBytesSync();
    await (FontLoader('GowunDodum')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });
  for (final lang in ['ko', 'en']) {
    for (final name in ['checkIn', 'missed', 'day', 'forgot', 'close', 'tasks', 'timer', 'reward', 'doneEarly', 'records']) {
      testWidgets('$lang $name', (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        var now = DateTime(2026, 12, 7, 14);
        final c = AppController(storage: MemoryStorage(), clock: () => now);
        await c.load();
        await c.setLang(lang);
        await c.onboard(goal: 'g', species: Species.rabbit, petName: '보리');
        await c.addTask('기타 연습하고 노래', TaskCategory.hobby, 90);
        await c.start(c.state.tasks.last.id);
        now = now.add(Duration(minutes: name == 'doneEarly' ? 40 : 97));
        StopResult? r;
        if (!const ['checkIn', 'timer', 'doneEarly'].contains(name)) r = await c.stop();
        if (name == 'missed') {
          now = now.add(const Duration(days: 4));
          c.checkDayChange();
        }
        if (name == 'checkIn') now = now.add(const Duration(hours: 7));
        await t.pumpWidget(MaterialApp(
          theme: haruTheme(),
          builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
          home: name == 'timer'
              ? TimerScreen(controller: c)
              : name == 'records'
                  ? Scaffold(body: RecordsScreen(controller: c))
                  : name == 'tasks'
                  ? TasksScreen(controller: c, pushed: true)
                  : Scaffold(body: Builder(builder: (ctx) => TextButton(
                      onPressed: () => switch (name) {
                            'checkIn' => showCheckIn(ctx, c),
                            'missed' => showMissedStamps(ctx, c),
                            'day' => showDaySheet(ctx, c, DateTime(2026, 12, 7)),
                            'forgot' => showForgotRecord(ctx, c, edit: c.state.sessions.single),
                            'reward' => showRewardDialog(ctx, r!, Species.rabbit, c),
                            'doneEarly' => confirmDoneEarly(ctx, c, c.state.tasks.last),
                            _ => showDayCloseSheet(ctx, c),
                          },
                      child: const Text('x')))),
        ));
        if (!const ['timer', 'tasks', 'records'].contains(name)) await t.tap(find.text('x'));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 400));
        }
        if (name == 'tasks') {
          await t.tap(find.byKey(const Key('addTask')));
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
        }
        if (name == 'records') {
          await t.scrollUntilVisible(find.byKey(const Key('weekSummary')), 200, scrollable: find.byType(Scrollable).first);
          await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
          await t.pump();
        }
        expect(t.takeException(), isNull);
        final ok = find.byKey(const Key('stampOk'));
        if (name == 'missed') {
          await t.ensureVisible(ok);
          await t.pump();
          await t.tap(ok);
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
          expect(ok, findsNothing);
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
  }

  testWidgets('할 일이 많아도 기록 추가 창의 단추까지 닿는다', (t) async {
    t.view.physicalSize = const Size(375, 667);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final now = DateTime(2026, 12, 7, 14);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: 'g', species: Species.rabbit, petName: '보리');
    for (var i = 0; i < 12; i++) {
      await c.addTask('조금 긴 이름의 할 일 $i', TaskCategory.hobby, 30);
    }
    await t.pumpWidget(MaterialApp(
      theme: haruTheme(),
      home: Scaffold(body: Builder(builder: (ctx) => TextButton(onPressed: () => showForgotRecord(ctx, c), child: const Text('x')))),
    ));
    await t.tap(find.text('x'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
    final chip = find.byKey(Key('forgotTask-${c.state.tasks.last.id}'));
    await t.ensureVisible(chip);
    await t.pump();
    await t.tap(chip);
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('forgotSave')));
    await t.pump();
    expect(find.byKey(const Key('forgotSave')).hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
