// 집 화면 오른쪽 위 나무 팻말: 날짜·시간·씨앗이 맞고, 분이 바뀌면 따라 바뀌고, 단추와 겹치지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  for (final size in const [Size(320, 568), Size(375, 667), Size(393, 852)]) {
    testWidgets('팻말 표시·갱신·겹침 없음 ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await initializeDateFormatting();
      var now = DateTime(2026, 12, 24, 22, 46, 30);
      final c = AppController(storage: MemoryStorage(), clock: () => now);
      await c.load();
      await c.onboard(goal: '목표', species: Species.cat, petName: '콩이');
      await c.setTutorialDone(true);
      await c.markEntered();
      await c.debugAddSeeds(123456 - c.state.seeds);
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(HaruApp(controller: c));
      await tester.pump(const Duration(seconds: 1));

      String text(String k) => tester.widget<Text>(find.byKey(Key(k))).data!;
      expect(text('hudDate'), '12월 24일 목');
      expect(text('hudTime'), '오후 10:46');
      expect(text('hudSeeds'), '123,456');

      final hud = tester.getRect(find.byKey(const Key('homeHud')));
      for (final k in ['houseCam', 'houseOverview', 'friendsButton']) {
        expect(hud.overlaps(tester.getRect(find.byKey(Key(k)))), isFalse, reason: k);
      }

      now = DateTime(2026, 12, 25, 0, 0, 0, 100);
      await tester.pump(const Duration(seconds: 31));
      expect(text('hudDate'), '12월 25일 금');
      expect(text('hudTime'), '오전 12:00');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
