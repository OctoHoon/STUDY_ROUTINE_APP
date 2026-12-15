import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/domain/wall.dart';

void main() {
  test('벽 장식을 사서 걸고, 옮기고, 떼고, 저장해도 남는다', () async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.cat, petName: '');
    c.state.seeds = 1000;
    expect(await c.buyWall('win_farm'), isTrue);
    expect(c.state.seeds, 500);
    expect(await c.buyWall('win_farm'), isFalse); // 두 번 못 산다
    await c.hangWall('win_farm', 'L1');
    expect(c.wallSlotOf('win_farm'), 'L1');
    await c.hangWall('win_farm', 'R2');
    expect(c.state.wall, {'R2': 'win_farm'});
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.wall, {'R2': 'win_farm'});
    await c.takeDownWall('win_farm');
    expect(c.state.wall, isEmpty);
    await c.hangWall('dec_clock', 'L1'); // 안 산 건 못 건다
    expect(c.state.wall, isEmpty);
  });

  test('기본 방은 원래 창문 자리를 비워 둔다', () {
    expect(wallSlotsFor('basic').map((s) => s.id), isNot(contains('R1')));
    expect(wallSlotsFor('farm').length, wallSlots.length);
    for (final w in wallCatalog) {
      expect(w.price, greaterThan(0));
    }
  });
}
