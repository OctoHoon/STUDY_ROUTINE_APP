// 화면 크기·언어별로 주요 화면을 띄워 넘침(노란 줄무늬) 오류가 없는지 본다(12-22 전체 점검).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/l10n/tr.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  for (final lang in AppLang.values) {
    for (final size in const [Size(320, 568), Size(375, 667), Size(430, 932)]) {
      testWidgets('넘침 없음: ${lang.name} ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await initializeDateFormatting();
        var now = DateTime(2026, 12, 7, 20);
        final c = AppController(storage: MemoryStorage(), clock: () => now);
        await c.load();
        await c.setLang(lang.name);
        await c.onboard(goal: lang == AppLang.ko ? '올해 꼭 자격증 시험에 합격하기' : 'Pass the certification exam this year', species: Species.sprout, petName: '');
        await c.setTutorialDone(true);
        await c.markEntered();
        await c.debugAddSeeds(5000);
        final t = c.state.tasks.first;
        await c.start(t.id);
        now = now.add(const Duration(minutes: 95));
        await c.stop();
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        addTearDown(() => setAppLang(AppLang.ko));

        var step = 'home';
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          if (d.toStringShort().contains('rendering')) debugPrint('넘침 위치[$step]: ${d.toStringShort()}\n${(d.informationCollector?.call() ?? []).map((e) => e.toString()).join('\n')}');
          old?.call(d);
        };
        addTearDown(() => FlutterError.onError = old);
        await tester.pumpWidget(HaruApp(controller: c));
        await tester.pump(const Duration(seconds: 1));
        Future<void> settle([String? name]) async {
          if (name != null) step = name;
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
        }

        await settle();
        // 아래 탭 네 개를 차례로.
        final nav = find.byType(NavigationDestination);
        for (var i = 0; i < nav.evaluate().length; i++) {
          await tester.tap(nav.at(i));
          await settle('tab$i');
        }
        await tester.tap(nav.at(0));
        await settle();
        // 기록 중 화면
        await c.start(t.id);
        await settle('timer');
        now = now.add(const Duration(minutes: 7));
        await settle();
        await c.pauseActive();
        await settle();
        await c.cancelActive();
        await settle();
        // 넘침이 있으면 테스트 틀이 오류로 알린다.
      });
    }
  }
}
