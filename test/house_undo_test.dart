import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/furniture.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';
import 'package:haru_sprout/ui/screens/decorate_screen.dart';

Future<AppController> _c() async {
  final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
  await c.load();
  await c.onboard(goal: 'x', species: Species.cat, petName: '');
  c.state.seeds = 100000;
  return c;
}

Future<void> _open(WidgetTester t, AppController c) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: DecorateScreen(controller: c, embedded: true)));
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('되돌리기는 가구·벽·벽지를 앞 모습으로, 씨앗과 산 물건은 그대로(12-29)', () async {
    final c = await _c();
    final before = c.houseLayout();
    await c.putAway('desk_wood');
    await c.takeDownWall(houseWindowId);
    expect(await c.buySkin('farm', floor: true), isTrue);
    final seeds = c.state.seeds;
    expect(before.same(c.houseLayout()), isFalse);
    await c.restoreHouseLayout(before);
    expect(before.same(c.houseLayout()), isTrue);
    expect(c.placementOf('desk_wood'), isNotNull);
    expect(c.state.roomFloors, isEmpty);
    expect(c.state.seeds, seeds);
    expect(c.ownsSkin(houseSkinById('farm', floor: true)!), isTrue);
  });

  test('벽 장식은 하나만 뗄 수 있고, 걸린 자리에 바꿔 걸 수 있다(12-29)', () async {
    final c = await _c();
    final wins = [for (final e in c.state.wall.entries) if (e.value == houseWindowId) e.key];
    expect(wins.length, 2);
    await c.takeDownWall(houseWindowId, slot: wins.first);
    expect(c.wallHungCount(houseWindowId), 1);
    await c.buyWall('win_farm');
    expect(await c.replaceWall('win_farm', wins.last), isTrue);
    expect(c.state.wall[wins.last], 'win_farm');
    expect(c.wallHungCount(houseWindowId), 0);
    expect(c.wallCount(houseWindowId), 2);
    expect(await c.replaceWall('win_farm', mottoSlotId), isFalse); // 다짐 액자는 그대로
    expect(await c.replaceWall('dec_lights', wins.last), isFalse); // 안 가진 것·줄 장식
    expect(c.state.wall[wins.last], 'win_farm');
  });

  testWidgets('돌려 본 가구를 사면 돌린 그대로 놓이고, 되돌리기로 뺄 수 있다(12-29)', (t) async {
    final c = await _c();
    await _open(t, c);
    await t.tap(find.byKey(const Key('item-desk_pink')));
    await _settle(t);
    await t.tap(find.byKey(const Key('tryRotate')));
    await _settle(t);
    await t.tap(find.byKey(const Key('tryBuy')));
    await _settle(t);
    expect(c.placementOf('desk_pink')?.rot, 2);
    await t.tap(find.byKey(const Key('houseUndo')));
    await _settle(t);
    expect(c.placementOf('desk_pink'), isNull);
    expect(c.owns('desk_pink'), isTrue);
    expect(find.byKey(const Key('houseUndo')), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('벽 장식은 사기 전에 걸어 보고, 그만두면 그대로(12-29)', (t) async {
    final c = await _c();
    await _open(t, c);
    await t.tap(find.byKey(const Key('shopGroup-house')));
    await _settle(t);
    await t.tap(find.text('벽 장식'));
    await _settle(t);
    final wall = Map.of(c.state.wall), seeds = c.state.seeds;
    await t.tap(find.byKey(const Key('wallItem-win_farm')));
    await _settle(t);
    expect(find.byKey(const Key('tryBuy')), findsOneWidget);
    expect(c.state.wall, wall);
    await t.tap(find.byKey(const Key('tryCancel')));
    await _settle(t);
    expect(c.state.seeds, seeds);
    await t.tap(find.byKey(const Key('wallItem-win_farm')));
    await _settle(t);
    await t.tap(find.byKey(const Key('tryBuy')));
    await _settle(t);
    expect(c.wallHungCount('win_farm'), 1);
    expect(c.state.seeds, seeds - 500);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('방이 여럿이어도 보고 있는 방에 먼저 놓아 보고, 큰 글씨에서도 넘치지 않는다(12-29)', (t) async {
    final c = await _c();
    await c.buyRoom(4);
    await c.buyRoom(2);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(t, c);
    await _settle(t);
    await t.tap(find.byKey(const Key('item-desk_pink')));
    await _settle(t);
    await t.tap(find.byKey(const Key('tryBuy')));
    await _settle(t);
    final p = c.placementOf('desk_pink')!;
    expect(c.houseMap.roomAt(p.x, p.y)!.id, startRoomId);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('가진 것만 보기(12-29)', (t) async {
    final c = await _c();
    await _open(t, c);
    expect(find.byKey(const Key('item-desk_pink')), findsOneWidget);
    await t.tap(find.byKey(const Key('ownedOnly')));
    await _settle(t);
    expect(find.byKey(const Key('item-desk_pink')), findsNothing);
    expect(find.byKey(const Key('item-desk_wood')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  test('집 모습 비교는 순서와 상관없다', () async {
    final c = await _c();
    final a = c.houseLayout();
    final p = c.placementOf('plant')!;
    c.state.house
      ..remove(p)
      ..add(HousePlacement(itemId: 'plant', x: p.x, y: p.y));
    expect(a.same(c.houseLayout()), isTrue);
  });
}
