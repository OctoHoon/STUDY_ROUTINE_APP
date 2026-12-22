import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/furniture.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/wall.dart';

void main() {
  test('책상이 여럿이면 펫에게 가까운 책상, 할 일 이름에 맞는 운동기구', () {
    final a = HousePlacement(itemId: 'desk_wood', x: 15, y: 17);
    final b = HousePlacement(itemId: 'desk_wood', x: 33, y: 17);
    final run = HousePlacement(itemId: 'treadmill', x: 20, y: 17);
    final yoga = HousePlacement(itemId: 'yoga', x: 35, y: 21);
    final map = HouseMap({6, 4}, [a, b, run, yoga]);
    expect(map.pick(FurnitureRole.study, from: (16, 21)), same(a));
    expect(map.pick(FurnitureRole.study, from: (34, 22)), same(b));
    expect(map.pick(FurnitureRole.exercise, title: '아침 요가', from: (16, 21)), same(yoga));
    expect(map.pick(FurnitureRole.exercise, title: '운동', from: (16, 21)), same(run));
    expect(map.pick(FurnitureRole.exercise, title: '운동', from: (36, 24)), same(yoga));
    expect(houseItemsForTitle('저녁 러닝'), {'treadmill'});
  });

  test('이름에 맞는 가구가 없으면 기록마다 무작위, 같은 기록 동안엔 같은 가구', () {
    final run = HousePlacement(itemId: 'treadmill', x: 14, y: 18);
    final yoga = HousePlacement(itemId: 'yoga', x: 24, y: 18);
    final map = HouseMap({6}, [run, yoga]);
    final got = <String>{};
    for (var s = 0; s < 20; s++) {
      final p = map.pick(FurnitureRole.exercise, title: '운동', from: (16, 21), seed: s)!;
      expect(map.pick(FurnitureRole.exercise, title: '운동', from: (16, 21), seed: s), same(p));
      got.add(p.itemId);
    }
    expect(got, {'treadmill', 'yoga'});
    // 이름이 맞으면 씨앗과 상관없이 그 가구.
    expect(map.pick(FurnitureRole.exercise, title: '달리기', seed: 3), same(run));
  });
  test('거실 벽 고리는 다짐 액자 양옆에 같은 간격으로, 겹치지 않게 놓인다', () {
    final open = {6};
    expect(houseCanHang({}, open, freeMottoId, mottoSlotId), isTrue);
    final hooks = houseWallSlots.where((s) => s.room == 6 && !s.garland && s.id != mottoSlotId).toList();
    // 12-22: 칸마다 고리. 다짐 액자와 겹치는 칸은 못 걸고, 양옆 빈 벽엔 건다.
    final r = houseRoomById(6);
    expect(hooks.length, r.right - r.left + 1);
    final m = houseWallSlotById(mottoSlotId)!;
    final fits = [for (final h in hooks) if (houseCanHang({mottoSlotId: freeMottoId}, open, 'win_basic', h.id)) h];
    expect(fits.any((h) => h.cx < m.cx), isTrue);
    expect(fits.any((h) => h.cx > m.cx), isTrue);
    for (final h in fits) {
      expect((h.cx - m.cx).abs(), greaterThanOrEqualTo((houseMottoSize.width + houseWallArt) / 2));
    }
    for (final c in houseWindowCols(r)) {
      expect(houseCanHang({mottoSlotId: freeMottoId}, open, houseWindowId, 'h6-$c'), isTrue);
    }
    // 줄 장식은 고리에 못 걸고, 고리용 장식은 줄 자리에 못 건다.
    final g = houseWallSlots.firstWhere((s) => s.room == 6 && s.garland);
    expect(houseCanHang({}, open, 'dec_lights', hooks[0].id), isFalse);
    expect(houseCanHang({}, open, 'win_basic', g.id), isFalse);
    expect(houseCanHang({mottoSlotId: freeMottoId}, open, 'dec_lights', g.id), isTrue);
  });

  test('침대가 여럿이면 침실 침대에서 잔다', () {
    final a = HousePlacement(itemId: 'bed_quilt', x: 14, y: 22);
    final b = HousePlacement(itemId: 'bed_quilt', x: 32, y: 22);
    expect(HouseMap({6, 4}, [b, a]).bed(), same(b));
    expect(HouseMap({6}, [a]).bed(), same(a));
  });
}
