import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/widgets/house_sizes.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);

  test('모든 가구의 모든 방향에 그림이 있다', () {
    for (final id in houseFootprints.keys) {
      for (var r = 0; r < houseTurnCount(id); r++) {
        if (houseFrontBackOnly(id) && r.isOdd) continue;
        final p = HousePlacement(itemId: id, x: 0, y: 0, rot: r);
        expect(houseFurnitureSizes.containsKey(p.artId), isTrue, reason: p.artId);
      }
    }
  });

  test('침대: 세로는 정면 그림 3×5칸, 바구니는 좌우 뒤집기만', () {
    final v = HousePlacement(itemId: 'bed_cloud', x: 0, y: 0, rot: 1);
    expect((v.artId, v.w, v.h, v.quarterTurns), ('bed_cloud_front', 3, 5, 0));
    expect(HousePlacement(itemId: 'bed_cloud', x: 0, y: 0, rot: 2).flipped, isTrue);
    expect(houseTurnCount('bed_basket'), 2);
    expect(HousePlacement(itemId: 'bed_basket', x: 0, y: 0, rot: 1).size, (4, 3));
  });

  test('비스듬히 놓였던 냉장고는 한 번만 정면으로 돌리고, 그 뒤 고른 방향은 지킨다', () async {
    final store = MemoryStorage();
    var c = AppController(storage: store, clock: () => DateTime(2026, 12, 27, 14));
    await c.load();
    await c.onboard(goal: '시험', species: Species.cat, petName: '콩이');
    c.state.owned
      ..add('fridge')
      ..remove('front1227');
    c.state.house
      ..clear()
      ..add(HousePlacement(itemId: 'fridge', x: 16, y: 18));
    await c.setSound(false); // 저장
    c = AppController(storage: store, clock: () => DateTime(2026, 12, 27, 15));
    await c.load();
    expect(c.placementOf('fridge')!.artId, 'fridge_front');
    expect(await c.rotate('fridge'), isTrue);
    expect(c.placementOf('fridge')!.rot, 0);
    c = AppController(storage: store, clock: () => DateTime(2026, 12, 27, 16));
    await c.load();
    expect(c.placementOf('fridge')!.rot, 0);
  });
}
