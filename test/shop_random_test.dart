// 상점·꾸미기를 아무 데나 눌러 보며 오류·겹친 가구·모자란 씨앗·넘친 글자가 없는지 본다(1-2). 씨(seed)가 같으면 늘 같은 차례.
// 더 많이 돌리려면 --dart-define=FROM=100 처럼 시작 씨를 바꾼다.
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';
import 'package:haru_sprout/ui/screens/decorate_screen.dart';
import 'package:haru_sprout/ui/widgets/house_stage.dart';

void main() {
  const from = int.fromEnvironment('FROM', defaultValue: 48);
  for (var seed = from; seed < from + 4; seed++) {
    testWidgets('상점 마구 누르기 $seed', (t) async {
      final rnd = Random(seed);
      final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
      await c.load();
      await c.onboard(goal: 'x', species: Species.cat, petName: '');
      c.state.seeds = [1500, 60000, 300000][seed % 3];
      if (seed.isEven) for (final r in [4, 2, 1, 5, 0].take(1 + seed % 5)) { await c.buyRoom(r); }
      t.view.physicalSize = seed % 4 == 1 ? const Size(320, 568) : const Size(390, 844);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = const [1.0, 1.0, 1.0, 1.3, 2.0][seed % 5];
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: DecorateScreen(controller: c, embedded: true)));
      await t.pump(const Duration(milliseconds: 300));
      final log = <String>[];
      void check() {
        final e = t.takeException();
        String? bad = e == null ? null : 'EXC $e';
        final keys = {for (final p in c.state.house) p.key};
        if (keys.length != c.state.house.length) bad = 'dup';
        for (final p in c.state.house) {
          if (!c.houseMap.canPlace(p, ignore: p)) bad = 'overlap ${p.key} ${p.x},${p.y}';
          if (!c.owns(p.key)) bad = 'unowned ${p.key}';
        }
        if (c.state.seeds < 0) bad = 'seeds';
        for (final w in wallCatalog) {
          if (c.wallHungCount(w.id) > c.wallCount(w.id)) bad = 'hung ${w.id}';
        }
        for (final e in c.state.wall.entries) {
          final rest = Map.of(c.state.wall)..remove(e.key);
          if (houseWallSlotById(e.key) != null && !(wallItemById(e.value)?.motto ?? false) && !houseCanHang(rest, c.state.rooms, e.value, e.key)) bad = 'wall ${e.key} ${e.value}';
        }
        final s = t.widget<HouseStage>(find.byType(HouseStage));
        if (s.selected != null && !c.owns(s.selected!)) bad = 'selected unowned';
        if (bad != null) fail('$bad\n${log.skip(max(0, log.length - 12)).join('\n')}');
      }

      for (var i = 0; i < 220; i++) {
        final stage = t.getRect(find.byType(HouseStage));
        Offset inHouse() => Offset(stage.left + 4 + rnd.nextDouble() * (stage.width - 8), stage.top + 4 + rnd.nextDouble() * (stage.height - 8));
        final k = rnd.nextInt(10);
        if (find.byType(AlertDialog).evaluate().isNotEmpty) {
          final b = find.descendant(of: find.byType(AlertDialog), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton && w.enabled));
          final n = b.evaluate().length;
          log.add('dialog');
          await t.tap(b.at(rnd.nextInt(n)), warnIfMissed: false);
        } else if (k < 2) {
          final p = inHouse();
          log.add('tap $p');
          await t.tapAt(p);
        } else if (k < 4) {
          final a = inHouse(), b = inHouse();
          log.add('drag $a $b');
          await t.timedDragFrom(a, b - a, const Duration(milliseconds: 200));
        } else {
          final f = find.byWidgetPredicate((w) {
            final key = w.key;
            if (key is! ValueKey<String>) return false;
            final v = key.value;
            return v.startsWith('item-') || v.startsWith('wallItem-') || v.startsWith('skin-') || v.startsWith('more-') || v.startsWith('shopGroup-') || v.startsWith('themeRoom-') || v.startsWith('wallSlot-') || v.startsWith('room-') || v.startsWith('lockedRoom') ||
                const ['tryBuy', 'tryCancel', 'tryRotate', 'houseUndo', 'ownedOnly', 'placeDone', 'putAwayButton', 'rotateButton', 'wallBuyMore', 'wallTakeDown', 'wallDone', 'houseOverview', 'skinMode'].contains(v);
          }).hitTestable();
          final sub = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SubTab').hitTestable();
          final useSub = rnd.nextInt(4) == 0 && sub.evaluate().isNotEmpty;
          final g = useSub ? sub : f;
          final n = g.evaluate().length;
          if (n == 0) continue;
          final e = g.at(rnd.nextInt(n));
          final key = (t.widget(e).key as ValueKey?)?.value;
          if (key == 'shopGroup-snack' || key == 'shopGroup-egg') if (rnd.nextInt(3) > 0) continue;
          log.add('press ${key ?? 'sub'}');
          await t.tap(e, warnIfMissed: false);
        }
        await t.pump(Duration(milliseconds: rnd.nextInt(2) == 0 ? 40 : 400));
        await t.pump(const Duration(milliseconds: 30));
        check();
        if (i % 10 == 9) {
          await t.pump(const Duration(milliseconds: 700));
          await t.pump(const Duration(milliseconds: 700));
          final pc = t.widget<PageView>(find.byKey(const ValueKey('shopPager'))).controller!;
          expect((pc.page! - pc.page!.round()).abs(), lessThan(0.01));
        }
      }
      await t.pump(const Duration(seconds: 4));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 4));
      final e = t.takeException();
      if (e != null) fail('끝 $e');
    });
  }
}
