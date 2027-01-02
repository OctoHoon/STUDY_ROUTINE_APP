// 1-2 사용자: "가구 배치하고서 집꾸미기 하면 방 선택이 안보임". 상점에서 탭·방을 오갈 때 남는 상태 시험.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';
import 'package:haru_sprout/ui/screens/decorate_screen.dart';
import 'package:haru_sprout/ui/widgets/house_stage.dart';

Future<AppController> _c({List<int> rooms = const [4, 2]}) async {
  final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
  await c.load();
  await c.onboard(goal: 'x', species: Species.cat, petName: '');
  c.state.seeds = 100000;
  for (final r in rooms) {
    await c.buyRoom(r);
  }
  return c;
}

Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester t, AppController c) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: DecorateScreen(controller: c, embedded: true)));
  await _settle(t);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await _settle(t);
}

/// 집 꾸미기 묶음의 작은 탭('벽지·바닥', '벽 장식')으로.
Future<void> _house(WidgetTester t, String tab) async {
  await _tap(t, 'shopGroup-house');
  await t.tap(find.text(tab));
  await _settle(t);
}

Finder _hf(String key) => find.byKey(ValueKey('hf-$key'));
HouseStage _stage(WidgetTester t) => t.widget<HouseStage>(find.byType(HouseStage));
int _viewRoom(WidgetTester t, AppController c) {
  final at = t.state<HouseStageState>(find.byType(HouseStage)).viewCenterTile;
  return houseRooms.firstWhere((r) => at.$1 >= r.left && at.$1 <= r.right && at.$2 >= r.y && at.$2 <= r.floorBottom).id;
}

void main() {
  testWidgets('가구를 사서 놓은 뒤 집 꾸미기로 가면 방 고르기가 보인다', (t) async {
    final c = await _c();
    await _open(t, c);
    await _tap(t, 'item-desk_pink');
    await _tap(t, 'tryBuy');
    expect(find.byKey(const Key('placeDone')), findsOneWidget);
    await _house(t, '벽지·바닥');
    expect(find.byKey(const Key('placeDone')), findsNothing);
    for (final r in [startRoomId, 4, 2]) {
      expect(find.byKey(Key('themeRoom-$r')), findsOneWidget);
    }
    expect(_stage(t).selected, isNull);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('고른 벽 장식도 다른 탭에 다녀오면 풀린다', (t) async {
    final c = await _c();
    await _open(t, c);
    await _house(t, '벽 장식');
    await _tap(t, 'wallItem-$houseWindowId');
    expect(find.byKey(const Key('wallDone')), findsOneWidget);
    await t.tap(find.text('벽지·바닥'));
    await _settle(t);
    await t.tap(find.text('벽 장식'));
    await _settle(t);
    expect(find.byKey(const Key('wallDone')), findsNothing);
    expect(find.byKey(const Key('themeRoom-4')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('보고 있는 방 그대로 집 꾸미기로 넘어가고, 둘러보면 고른 방도 따라간다', (t) async {
    final c = await _c();
    await _open(t, c);
    final house = t.getRect(find.byType(HouseStage));
    // 손가락으로 왼쪽으로 밀어 오른쪽 방으로.
    for (var i = 0; i < 2; i++) {
      await t.dragFrom(house.centerRight - Offset(20, -house.height * 0.42), const Offset(-330, 0));
      await _settle(t);
    }
    await _house(t, '벽지·바닥');
    expect(_viewRoom(t, c), 4);
    await _tap(t, 'skin-wall-farm');
    await _tap(t, 'tryBuy');
    expect(c.themeOfRoom(4), 'farm');
    expect(c.themeOfRoom(startRoomId), 'basic');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('자리가 없어 못 놓은 가구를 고른 채로도 다른 가구를 눌러 고를 수 있다', (t) async {
    final c = await _c(rooms: const []);
    await c.buy('desk_pink');
    // 방을 꽉 채운다.
    final room = houseRoomById(startRoomId);
    var n = 0;
    c.state.house
      ..clear()
      ..addAll([
        for (var y = room.floorTop; y <= room.floorBottom; y++)
          for (var x = room.left; x <= room.right; x++) HousePlacement(itemId: 'plant', x: x, y: y, copy: n++ == 0 ? 0 : n),
      ]);
    await _open(t, c);
    await _tap(t, 'item-desk_pink');
    expect(c.placementOf('desk_pink'), isNull);
    expect(_stage(t).selected, 'desk_pink');
    await t.tapAt(t.getCenter(find.byType(HouseStage)) + const Offset(0, 30));
    await _settle(t);
    expect(_stage(t).selected, startsWith('plant'));
    expect(find.byKey(const Key('putAwayButton')), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('창문 앞 키 큰 가구를 누르면 창문이 아니라 가구가 골라진다', (t) async {
    final c = await _c(rooms: const []);
    final win = c.state.wall.entries.firstWhere((e) => e.value == houseWindowId).key;
    final cx = houseWallSlotById(win)!.cx;
    final room = houseRoomById(startRoomId);
    await c.putAway('bookshelf');
    final shelf = HousePlacement(itemId: 'bookshelf', x: 0, y: 0);
    final x = (cx / houseTile - shelf.w / 2).round();
    for (final p in [...c.state.house]) {
      if (p.y < room.floorTop + 2 && p.x < x + shelf.w && p.x + p.w > x) await c.putAway(p.key);
    }
    expect(await c.place('bookshelf', x, room.floorTop), isTrue);
    await _open(t, c);
    // 책장 그림 위쪽(창문과 겹친 곳).
    final r = t.getRect(_hf('bookshelf'));
    await t.tapAt(Offset(r.center.dx, r.top + r.height * 0.35));
    await _settle(t);
    expect(_stage(t).selected, 'bookshelf');
    expect(find.byKey(const Key('wallDone')), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('걸어 보는 장식을 못 거는 칸에 끌어 놓아도 걸려 있던 장식은 그대로', (t) async {
    final c = await _c(rooms: const []);
    await _open(t, c);
    await _house(t, '벽 장식');
    await _tap(t, 'wallItem-win_farm');
    final win = c.state.wall.entries.firstWhere((e) => e.value == houseWindowId).key;
    final wall = Map.of(c.state.wall);
    final s = _stage(t);
    s.onWallItemTap!(houseWindowId, win); // 기본 창문 자리로 걸어 본다
    await _settle(t);
    expect(_stage(t).wallTrySlot, win);
    _stage(t).onWallMove!(win, mottoSlotId);
    final free = houseWallSlots.firstWhere((h) => h.room == startRoomId && h.id != mottoSlotId && h.id != win && !h.garland && !wall.containsKey(h.id) && houseCanHang(wall, c.state.rooms, 'win_farm', h.id));
    await _settle(t);
    expect(c.state.wall, wall);
    expect(_stage(t).wallTrySlot, win);
    _stage(t).onWallMove!(win, free.id);
    await _settle(t);
    expect(c.state.wall, wall);
    expect(_stage(t).wallTrySlot, free.id);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('사기 단추를 잇달아 눌러도 벽 장식은 하나만 사진다', (t) async {
    final c = await _c();
    await _open(t, c);
    await _house(t, '벽 장식');
    final seeds = c.state.seeds;
    await _tap(t, 'wallItem-win_farm');
    await t.tap(find.byKey(const Key('tryBuy')));
    await t.tap(find.byKey(const Key('tryBuy')), warnIfMissed: false);
    await _settle(t);
    expect(c.wallCount('win_farm'), 1);
    expect(c.state.seeds, seeds - 500);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('벽지를 미리 보는 동안 창문·가구를 눌러도 그대로고, 되돌리기는 미리 보기만 그만둔다', (t) async {
    final c = await _c(rooms: const []);
    await _open(t, c);
    await _tap(t, 'item-desk_wood');
    await _tap(t, 'putAwayButton');
    await _house(t, '벽지·바닥');
    await _tap(t, 'skin-wall-farm');
    await t.tapAt(t.getCenter(_hf('bookshelf')));
    await _settle(t);
    final win = c.state.wall.entries.firstWhere((e) => e.value == houseWindowId).key;
    await t.tapAt(t.getCenter(find.byKey(Key('wallHung-$win'))));
    await _settle(t);
    expect(find.byKey(const Key('tryBuy')), findsOneWidget);
    expect(_stage(t).selected, isNull);
    await _tap(t, 'houseUndo');
    expect(find.byKey(const Key('tryBuy')), findsNothing);
    expect(c.placementOf('desk_wood'), isNull);
    await _tap(t, 'houseUndo');
    expect(c.placementOf('desk_wood'), isNotNull);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('탭을 잇달아 눌러도 마지막에 누른 탭과 목록이 맞는다', (t) async {
    final c = await _c();
    await _open(t, c);
    await t.tap(find.byKey(const Key('shopGroup-egg')));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('shopGroup-furniture')));
    await t.pump(const Duration(milliseconds: 60));
    await t.tap(find.byKey(const Key('shopGroup-house')));
    await t.pump(const Duration(milliseconds: 60));
    await t.tap(find.text('벽지·바닥'));
    final seen = <bool>[];
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 30));
      seen.add(find.byKey(const Key('themeRoom-4')).evaluate().isNotEmpty);
    }
    expect(seen, everyElement(isTrue)); // 가는 도중 다른 탭으로 튀지 않는다
    expect(find.byKey(const Key('skinMode')).hitTestable(), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('방을 고르자마자 가구를 누르면 그 방에 놓아 본다', (t) async {
    final c = await _c();
    await _open(t, c);
    await t.tap(find.byKey(const Key('themeRoom-4')));
    await t.pump(const Duration(milliseconds: 16));
    await t.tap(find.byKey(const Key('item-desk_pink')));
    await _settle(t);
    final p = _stage(t).preview!.placement;
    expect(c.houseMap.roomAt(p.x, p.y)!.id, 4);
    await t.pump(const Duration(seconds: 3));
  });
}
