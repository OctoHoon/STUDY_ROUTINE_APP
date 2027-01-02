import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/hall.dart';
import 'package:haru_sprout/domain/notices.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/l10n/tr.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/keep_words.dart';
import 'package:haru_sprout/ui/screens/day_close_sheet.dart';
import 'package:haru_sprout/ui/widgets/forgot_record.dart';
import 'package:haru_sprout/ui/widgets/pet_sprite.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 1-2 점검에서 찾은 첫 사용·설정·알림·영어·큰 글씨 버그들.
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    // 시험용 네모 글꼴은 실제보다 넓어서, 넘치는지 보려면 앱 글꼴을 쓴다.
    final font = File('assets/fonts/GowunDodum-Regular.ttf').readAsBytesSync();
    await (FontLoader('GowunDodum')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });
  tearDown(() => setAppLang(AppLang.ko));

  Future<AppController> ready({String petName = '', String Function()? device, Species species = Species.cat}) async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 10), deviceLang: device);
    await c.load();
    await c.onboard(goal: '합격', species: species, petName: petName);
    await c.setTutorialDone(true);
    await c.markEntered();
    return c;
  }

  Future<void> show(WidgetTester t, AppController c, {Size size = const Size(390, 844), double scale = 1}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(HaruApp(controller: c));
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('내보내기를 못 하면 설정 창 위에 알린다', (t) async {
    final c = await ready();
    await show(t, c);
    await t.tap(find.byKey(const Key('settingsButton')));
    await settle(t);
    await t.ensureVisible(find.byKey(const Key('exportCsv')));
    await t.pump();
    // 시험에는 공유 창이 없어 늘 실패한다.
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('exportCsv')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(t);
    expect(find.text(keepWords('내보내기를 못 했어요.')).hitTestable(), findsOneWidget);
    await t.tap(find.text('확인'));
    await settle(t);
    expect(find.text(keepWords('내보내기를 못 했어요.')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets("'기록' 쪽에서 안내를 다시 보면 '오늘' 쪽으로 넘어와 할 일을 비춘다", (t) async {
    final c = await ready();
    await show(t, c);
    await t.tap(find.byKey(const Key('page-1')));
    await settle(t);
    expect(find.byKey(const Key('todayPage')).hitTestable(), findsNothing);
    await c.setTutorialDone(false);
    await settle(t);
    expect(find.byKey(const Key('tutorialCard')), findsOneWidget);
    expect(find.byKey(const Key('todayPage')), findsOneWidget);
    expect(t.widget<PageView>(find.byKey(const Key('homePager'))).controller!.page, 0);
    await t.pumpWidget(const SizedBox());
  });

  test('언어를 바꾸면 따로 안 지은 펫 이름도 바뀌고, 지은 이름은 그대로', () async {
    final c = await ready();
    expect(c.state.petName, '고양이');
    await c.achieveGoal();
    await c.setLang('en');
    expect(c.state.petName, 'Cat');
    expect(c.doneGoals.single.pets.single.name, 'Cat');
    expect(c.state.petLog.last['name'], 'Cat');
    await c.setLang('ko');
    expect(c.state.petName, '고양이');

    final d = await ready(petName: '콩이');
    await d.setLang('en');
    expect(d.state.petName, '콩이');
  });

  test('휴대폰 언어가 바뀌면 따라가되, 설정에서 고른 언어는 지킨다', () async {
    var dev = 'ko';
    final c = await ready(device: () => dev);
    dev = 'en';
    await c.deviceLangChanged();
    expect(appLang, AppLang.en);
    expect(c.state.petName, 'Cat');
    await c.setLang('ko');
    await c.deviceLangChanged();
    expect(appLang, AppLang.ko);
  });

  test('이룬 다짐의 활동 이름은 영어로 적힌 예전 저장본도 지금 언어로', () {
    expect(DoneGoal.fromMap(0, {'top': 'Study'}).top, '학습');
    expect(DoneGoal.fromMap(0, {'top': 'study'}).top, '학습');
  });

  test('알림을 견줄 때 시간대에 상관없이 순간으로 견준다', () {
    final at = DateTime(2026, 12, 7, 21);
    expect(Notice(1, at, 'a', 'b').key, contains(at.toUtc().toIso8601String()));
  });

  testWidgets('작은 폰에서 글자를 두 배로 키워도 이름이 안 잘리고, 도장 창의 단추가 화면 안에 있다', (t) async {
    final c = await ready(petName: 'Sprinkles');
    await show(t, c, size: const Size(320, 568), scale: 2);
    final name = t.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('petNameTap')), matching: find.byType(RichText)));
    expect(name.didExceedMaxLines, isFalse);
    showStampCelebration(t.element(find.byKey(const Key('todayPage'))), petStageAsset(Species.cat, 1),
        StampResult(day: '2026-12-07', streak: 30, stamped: true, stageBefore: 1, stageAfter: 1, attendanceSeeds: 10, streakSeeds: 200),
        stamps: {'2026-12-07'});
    await settle(t);
    await t.pump(const Duration(seconds: 1));
    final ok = find.byKey(const Key('stampOk'));
    expect(t.getRect(ok).bottom, lessThanOrEqualTo(568));
    await t.tap(ok);
    await settle(t);
    expect(ok, findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('벽 장식·가구를 고른 막대가 좁은 영어 화면에서 안 넘친다', (t) async {
    final c = await ready();
    await c.setLang('en');
    await c.debugAddSeeds(5000);
    await show(t, c, size: const Size(320, 568), scale: 2);
    await t.tap(find.byIcon(Icons.storefront_outlined));
    await settle(t);
    await t.tap(find.byKey(const Key('shopGroup-house')));
    await settle(t);
    await t.tap(find.text('Wall decor'));
    await settle(t);
    await t.scrollUntilVisible(find.byKey(const Key('wallItem-win_house')), 60, scrollable: find.ancestor(of: find.byWidgetPredicate((w) => '${w.key}'.contains('wallItem-')).first, matching: find.byType(Scrollable)).first);
    await t.ensureVisible(find.byKey(const Key('wallItem-win_house')));
    await settle(t);
    await t.tap(find.byKey(const Key('wallItem-win_house')));
    await settle(t);
    expect(find.byKey(const Key('wallDone')).hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final lang in ['ko', 'en']) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('오늘 기록·지난 날·알 칸이 안 넘친다 ($lang ×$scale, 폭 320)', (t) async {
        var now = DateTime(2026, 12, 7, 10);
        final c = AppController(storage: MemoryStorage(), clock: () => now);
        await c.load();
        await c.setLang(lang);
        await c.onboard(goal: 'Pass', species: Species.cat, petName: '');
        await c.setTutorialDone(true);
        await c.markEntered();
        await c.start(c.state.tasks.first.id);
        now = now.add(const Duration(minutes: 150));
        await c.stop();
        now = now.add(const Duration(minutes: 5));
        await show(t, c, size: const Size(320, 568), scale: scale);
        await settle(t);
        final ctx = t.element(find.byKey(const Key('todayPage')));
        final nav = Navigator.of(ctx, rootNavigator: true);
        showTodayRecords(ctx, c);
        await settle(t);
        expect(t.takeException(), isNull);
        nav.pop();
        await settle(t);
        await t.tap(find.byKey(const Key('page-1')));
        await settle(t);
        final past = find.byKey(const Key('day-2026-12-07'));
        await t.ensureVisible(past);
        await t.pump();
        await t.tap(past);
        await settle(t);
        expect(t.takeException(), isNull);
        nav.pop();
        await settle(t);
        await t.tap(find.byIcon(Icons.storefront_outlined));
        await settle(t);
        await t.tap(find.byKey(const Key('shopGroup-egg')));
        await settle(t);
        expect(find.byKey(const Key('egg-sprout')), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
