import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/domain/furniture.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/wall.dart';

void main() {
  test('책상이 여럿이면 펫에게 가까운 책상, 할 일 이름에 맞는 운동기구', () {
    final a = HousePlacement(itemId: 'desk_wood', x: 15, y: 17);
    final b = HousePlacement(itemId: 'desk_wood', x: 29, y: 17);
    final run = HousePlacement(itemId: 'treadmill', x: 20, y: 17);
    final yoga = HousePlacement(itemId: 'yoga', x: 31, y: 21);
    final map = HouseMap({6, 4}, [a, b, run, yoga]);
    expect(map.pick(FurnitureRole.study, from: (16, 21)), same(a));
    expect(map.pick(FurnitureRole.study, from: (30, 22)), same(b));
    expect(map.pick(FurnitureRole.exercise, title: '아침 요가', from: (16, 21)), same(yoga));
    expect(map.pick(FurnitureRole.exercise, title: '운동', from: (16, 21)), same(run));
    expect(map.pick(FurnitureRole.exercise, title: '운동', from: (32, 24)), same(yoga));
    expect(houseItemsForTitle('저녁 러닝'), {'treadmill'});
  });
  test('가훈 액자는 넓어서 옆 장식과 겹치는 자리엔 못 건다', () {
    final open = {6};
    expect(houseCanHang({}, open, freeMottoId, mottoSlotId), isTrue);
    final near = houseWallSlots.where((s) => s.room == 6 && (s.cx - 17 * houseTile).abs() < 80 && s.id != mottoSlotId).map((s) => s.id).toList();
    expect(near, isNotEmpty);
    for (final n in near) {
      expect(houseCanHang({mottoSlotId: freeMottoId}, open, 'win_basic', n), isFalse);
    }
    // 작은 장식은 멀리 떨어진 자리엔 걸린다.
    final far = houseWallSlots.firstWhere((s) => s.room == 6 && (s.cx - 17 * houseTile).abs() > 120);
    expect(houseCanHang({mottoSlotId: freeMottoId}, open, 'win_basic', far.id), isTrue);
  });

  test('침대가 여럿이면 침실 침대에서 잔다', () {
    final a = HousePlacement(itemId: 'bed_quilt', x: 14, y: 22);
    final b = HousePlacement(itemId: 'bed_quilt', x: 28, y: 22);
    expect(HouseMap({6, 4}, [b, a]).bed(), same(b));
    expect(HouseMap({6}, [a]).bed(), same(a));
  });
}
