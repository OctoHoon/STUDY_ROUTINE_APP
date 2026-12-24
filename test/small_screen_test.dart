import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/ui/widgets/tutorial.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/evolve_scene.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 작은 폰(아이폰 SE 크기)과 큰 글씨에서도 화면이 넘치지 않는지 탭을 다 돌아본다.
void main() {
  for (final (name, size, textScale) in [
    ('SE', const Size(320, 568), 1.0),
    ('보통 폰 + 큰 글씨', const Size(390, 844), 1.3),
  ]) {
    testWidgets('$name: 모든 탭과 시트가 넘치지 않는다', (t) async {
      await initializeDateFormatting('ko');
      var now = DateTime(2026, 12, 7, 20);
      final c = AppController(storage: MemoryStorage(), clock: () => now);
      await c.load();
      await c.onboard(goal: '올해 임용고시 꼭 합격하기 화이팅', species: Species.cat, petName: '구름이가너무좋아');
      await c.setTutorialDone(true);
      await c.addTask('아주 긴 이름의 영어 단어 외우기 할 일', c.state.tasks.first.category, 120);
      await c.start(c.state.tasks.first.id);
      now = now.add(const Duration(minutes: 30));
      await c.stop();
      t.view.physicalSize = size * 3;
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      await t.pumpWidget(HaruApp(controller: c));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: '집 첫 화면');
      await t.tap(find.byKey(const Key('page-1')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull, reason: '기록 칸');
      await t.tap(find.byKey(const Key('page-0')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      for (final tab in ['상점', '앨범', '집']) {
        await t.tap(find.text(tab).last);
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull, reason: '$tab 탭');
      }
      // 할 일 편집
      await t.dragUntilVisible(find.text('편집'), find.descendant(of: find.byKey(const Key('todayPage')), matching: find.byType(Scrollable)).first, const Offset(0, -150));
      await t.pump();
      await t.tap(find.text('편집'));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: '할 일 편집');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump(const Duration(milliseconds: 500));
      // 설정 시트
      await t.drag(find.descendant(of: find.byKey(const Key('todayPage')), matching: find.byType(Scrollable)).first, const Offset(0, 2000));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('settingsButton')));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: '설정');
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 500));
      // 하루 마감 시트 → 도장 쾅 → 축하
      await t.dragUntilVisible(find.byKey(TutorialKeys.close),
          find.descendant(of: find.byKey(const Key('todayPage')), matching: find.byType(Scrollable)).first, const Offset(0, -100));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(TutorialKeys.close));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull, reason: '하루 마감');
      await t.ensureVisible(find.byKey(const Key('stampButton')));
      await t.pump();
      await t.tap(find.byKey(const Key('stampButton')));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(t.takeException(), isNull, reason: '도장 축하');
      expect(find.byKey(const Key('stampOk')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('stampOk')));
      await t.pump();
      await t.tap(find.byKey(const Key('stampOk')));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.byKey(const Key('fortuneFruit')));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(t.takeException(), isNull, reason: '열매 글귀');
      await t.ensureVisible(find.byKey(const Key('fortuneKeep')));
      await t.pump();
      await t.tap(find.byKey(const Key('fortuneKeep')));
      await t.pump(const Duration(milliseconds: 600));
      // 도장 햇살 60으로 첫 진화: 눌러서 건너뛰고 닫는다.
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(EvolveScene), findsOneWidget);
      await t.tapAt(const Offset(20, 200));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(t.takeException(), isNull, reason: '진화');
      await t.tap(find.byKey(const Key('evolveOk')));
      await t.pump(const Duration(milliseconds: 600));
      // 기록 탭 날짜 시트, 도감 시트, 상점 모든 탭
      await t.tap(find.byKey(const Key('page-1')));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.ensureVisible(find.byKey(const Key('day-2026-12-07')));
      await t.pump();
      await t.tap(find.byKey(const Key('day-2026-12-07')));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull, reason: '날짜 시트');
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('앨범').last);
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.byKey(const Key('dex-cat')));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull, reason: '도감 시트');
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.text('상점').last);
      await t.pump(const Duration(milliseconds: 500));
      // 큰 묶음 탭 → 그 안의 작은 칩.
      const groups = {
        'furniture': ['책상', '운동', '침대', '취미', '꾸미기', '생활'],
        'house': ['집 넓히기', '벽지·바닥', '벽 장식'],
        'snack': <String>[],
        'egg': <String>[],
      };
      for (final g in groups.entries) {
        await t.tap(find.byKey(Key('shopGroup-${g.key}')));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '상점 ${g.key}');
        for (final tab in g.value) {
          final f = find.text(tab);
          if (f.hitTestable().evaluate().isEmpty) {
            final chips = find.ancestor(of: f, matching: find.byType(Scrollable)).first;
            await t.dragUntilVisible(f, chips, const Offset(-120, 0));
          }
          await t.tap(f.first);
          await t.pump(const Duration(milliseconds: 400));
          expect(t.takeException(), isNull, reason: '상점 $tab');
        }
      }
      await t.tap(find.text('집').last);
      await t.pump(const Duration(milliseconds: 500));
      // 기록 중 화면
      await c.start(c.state.tasks.last.id);
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: '기록 중');
      await t.pumpWidget(const SizedBox());
    });
  }
}
