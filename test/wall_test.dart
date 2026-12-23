import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';

void main() {
  test('벽 장식을 사서 걸고, 옮기고, 떼고, 저장해도 남는다', () async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    // 처음엔 나무 다짐 액자가 거실 벽에 걸려 있다(공짜 1개).
    // 거실 바깥 벽엔 기본 창문도 벽 장식으로 달려 있다(다짐 액자에 가리는 자리는 비움).
    final wins = {for (final e in c.state.wall.entries) if (e.value == houseWindowId) e.key};
    expect(wins, isNotEmpty);
    expect(c.wallCount(houseWindowId), greaterThanOrEqualTo(wins.length));
    await c.takeDownWall(houseWindowId);
    expect(c.state.wall, {defaultMottoSlot: freeMottoId});
    expect(c.wallCount(freeMottoId), 1);
    expect(c.mottoHung, isTrue);
    await c.hangWall(freeMottoId, defaultMottoSlot); // 같은 자리 누르면 뗀다
    expect(c.mottoHung, isFalse);
    await c.load(); // 뗀 뒤엔 다시 걸지 않는다(창문도)
    expect(c.state.wall, isEmpty);
    c.state.seeds = 1000;
    expect(await c.buyWall('win_farm'), isTrue);
    expect(c.state.seeds, 500);
    // 벽 칸마다 고리가 있다(12-22, 빈 벽엔 어디든). 장식 폭만큼 떨어진 자리 셋을 고른다.
    c.state.rooms.add(1);
    final all = houseWallSlots.where((s) => s.room == 1 && !s.garland && houseCanHang({}, c.state.rooms, 'win_farm', s.id)).toList();
    final mine = <HouseWallSlot>[];
    for (final s in all) {
      if (mine.isEmpty || s.cx - mine.last.cx >= houseWallWidth('win_farm') + 4) mine.add(s);
    }
    expect(mine.length, greaterThanOrEqualTo(3));
    // 붙은 칸끼리는 겹쳐서 함께 못 건다.
    expect(houseCanHang({all[0].id: 'win_farm'}, c.state.rooms, 'win_basic', all[1].id), isFalse);
    await c.hangWall('win_farm', mine[0].id);
    expect(c.wallSlotOf('win_farm'), mine[0].id);
    await c.hangWall('win_farm', mine[1].id);
    expect(c.state.wall, {mine[1].id: 'win_farm'});
    // 아직 안 연 방의 벽에는 못 건다.
    final locked = houseWallSlots.firstWhere((s) => s.room == 5);
    await c.hangWall('win_farm', locked.id);
    expect(c.state.wall, {mine[1].id: 'win_farm'});
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.wall, {mine[1].id: 'win_farm'});
    // 하나 더 사면 두 자리에 함께 건다. 같은 자리를 다시 누르면 뗀다.
    c.state.seeds = 1000;
    expect(await c.buyWall('win_farm'), isTrue);
    expect(c.wallCount('win_farm'), 2);
    await c.hangWall('win_farm', mine[0].id);
    expect(c.state.wall, {mine[0].id: 'win_farm', mine[1].id: 'win_farm'});
    await c.hangWall('win_farm', mine[2].id); // 둘 다 걸려 있으면 처음 것을 옮긴다
    expect(c.wallHungCount('win_farm'), 2);
    expect(c.state.wall.containsKey(mine[2].id), isTrue);
    await c.hangWall('win_farm', mine[2].id);
    expect(c.wallHungCount('win_farm'), 1);
    expect(AppState.fromJsonString(c.state.toJsonString()).wallOwned['win_farm'], 2);
    // 끌어서 옮기기: 붙은 칸(겹침)은 안 되고, 떨어진 칸은 된다.
    final at = c.wallSlotOf('win_farm')!;
    final i = all.indexWhere((x) => x.id == at);
    expect(await c.moveWall(at, all[i == 0 ? 1 : i - 1].id), isTrue); // 옆 고리(혼자면 된다)
    final at2 = c.wallSlotOf('win_farm')!;
    expect(await c.moveWall(at2, all[3].id), isTrue);
    await c.takeDownWall('win_farm');
    expect(c.state.wall, isEmpty);
    // 줄 장식은 벽 위쪽 줄 자리에만, 벽 폭을 꽉 채운다.
    c.state.seeds = 1000;
    expect(await c.buyWall('dec_lights'), isTrue);
    final g = houseWallSlots.firstWhere((s) => s.room == 1 && s.garland);
    await c.hangWall('dec_lights', all[0].id);
    expect(c.state.wall, isEmpty);
    await c.hangWall('dec_lights', g.id);
    expect(c.state.wall, {g.id: 'dec_lights'});
    expect(g.span, greaterThan(houseTile * 10));
    await c.takeDownWall('dec_lights');
    await c.hangWall('dec_clock', mine[0].id); // 안 산 건 못 건다
    expect(c.state.wall, isEmpty);
  });

  test('기본 방은 원래 창문 자리를 비워 둔다', () {
    expect(wallSlotsFor('basic').map((s) => s.id), isNot(contains('R1')));
    expect(wallSlotsFor('farm').length, wallSlots.length);
    for (final w in wallCatalog) {
      expect(w.price, greaterThan(0));
    }
  });

  test('다짐 액자는 사면 자리 하나에서 바꿔 건다(12-22)', () async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    c.state.seeds = 2000;
    expect(await c.buyWall('motto_snow'), isTrue);
    expect(await c.setMottoFrame('motto_snow'), isTrue);
    expect(c.state.wall[mottoSlotId], 'motto_snow');
    expect(c.state.wall.values.where((v) => wallItemById(v)!.motto).length, 1);
    expect(await c.setMottoFrame('motto_gold'), isFalse); // 안 산 액자
  });

  test('밤에 자는 펫을 누르면 30분 깨어 있다(12-22)', () async {
    var now = DateTime(2026, 12, 7, 23, 30);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    expect(c.petSleepingNow, isTrue);
    c.wakePet();
    expect(c.petSleepingNow, isFalse);
    now = now.add(const Duration(minutes: 31));
    expect(c.petSleepingNow, isTrue);
    now = DateTime(2026, 12, 8, 10);
    expect(c.petSleepingNow, isFalse);
  });

  test('줄 장식은 안 지은 방 문 자리를 넘어 벽 끝까지 이어진다(12-23)', () {
    final open = {startRoomId};
    final live = [for (final s in houseWallSlots) if (s.room == startRoomId && s.garland) houseGarlandSlot(s, open)].whereType<HouseWallSlot>().toList();
    expect(live.length, 1);
    final r = houseRoomById(startRoomId);
    expect(live.single.span, (r.right - r.left + 1) * houseTile - 8);
  });

  test('오른쪽 방도 위층을 짓기 전에 줄 장식을 걸 수 있다(12-23)', () {
    for (final r in houseRooms.where((r) => r.themeable)) {
      final open = {startRoomId, r.id};
      final live = [for (final s in houseWallSlots) if (s.room == r.id && s.garland) houseGarlandSlot(s, open)].whereType<HouseWallSlot>();
      expect(live, isNotEmpty, reason: '방 ${r.id}');
    }
  });

  test('방을 넓혀도 공짜 창문은 처음 방에만(12-23)', () async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    final before = c.wallCount(houseWindowId);
    c.state.seeds = 100000;
    final next = houseNextRoom(c.state.rooms)!;
    expect(await c.buyRoom(next.id), isTrue);
    expect(c.wallCount(houseWindowId), lessThanOrEqualTo(before));
    expect(c.state.wall.entries.where((e) => e.value == houseWindowId && houseWallSlotById(e.key)!.room == next.id), isEmpty);
  });
}
