import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/furniture.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  test('여러 개 살 수 있는 가구는 하나 더 사서 따로 놓고, 저장해도 남는다(12-23)', () async {
    final storage = MemoryStorage();
    final c = AppController(storage: storage, clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    c.state.seeds = 5000;
    expect(furnitureMulti('plant'), isTrue);
    expect(furnitureMulti('desk_wood'), isFalse);
    expect(await c.buyAnother('desk_wood'), isNull);
    // 기본 화분은 이미 집에 있다. 하나 더.
    final k = await c.buyAnother('plant');
    expect(k, 'plant#2');
    expect(c.state.seeds, 5000 - 120); // 공짜 기본 화분도 둘째부터는 값을 받는다
    expect(c.furnitureCount('plant'), 2);
    expect(c.spareFurnitureKey('plant'), 'plant#2');
    final map = c.houseMap;
    final r = houseRoomById(startRoomId);
    (int, int)? spot;
    for (var y = r.floorTop; y <= r.floorBottom && spot == null; y++) {
      for (var x = r.left; x <= r.right; x++) {
        if (map.canPlace(HousePlacement.ofKey('plant#2', x: x, y: y))) {
          spot = (x, y);
          break;
        }
      }
    }
    expect(await c.place('plant#2', spot!.$1, spot.$2), isTrue);
    expect(c.state.house.where((p) => p.itemId == 'plant').length, 2);
    expect(c.spareFurnitureKey('plant'), isNull);
    // 두 화분은 서로 겹칠 수 없다.
    final first = c.placementOf('plant')!;
    expect(c.houseMap.canPlace(HousePlacement.ofKey('plant#2', x: first.x, y: first.y), ignore: c.placementOf('plant#2')), isFalse);
    final c2 = AppController(storage: storage, clock: () => DateTime(2026, 12, 7, 9));
    await c2.load();
    expect(c2.placementOf('plant#2'), isNotNull);
    expect(c2.placementOf('plant#2')!.item.id, 'plant');
    await c2.putAway('plant#2');
    expect(c2.placementOf('plant'), isNotNull);
    expect(c2.placementOf('plant#2'), isNull);
  });
}
