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
    final mine = houseWallSlots.where((s) => s.room == startRoomId).toList();
    expect(mine.length, greaterThanOrEqualTo(3));
    await c.hangWall('win_farm', mine[0].id);
    expect(c.wallSlotOf('win_farm'), mine[0].id);
    await c.hangWall('win_farm', mine[1].id);
    expect(c.state.wall, {mine[1].id: 'win_farm'});
    // 아직 안 연 방의 벽에는 못 건다.
    final locked = houseWallSlots.firstWhere((s) => s.room == 1);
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
    await c.takeDownWall('win_farm');
    expect(c.state.wall, isEmpty);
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
}
