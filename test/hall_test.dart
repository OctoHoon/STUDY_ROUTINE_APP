import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/domain/wall.dart' show houseWindowId;
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';

void main() {
  test('다짐을 이루면 기간·기록·함께한 펫이 명예의 전당에 남고 금색 액자가 벽에 걸린다', () async {
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '영어 단어 1000개', species: Species.sprout, petName: '콩이');
    expect(c.state.goalSince, '2026-12-07');
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 40));
    await c.stop();
    await c.closeDay();
    // 이틀 뒤 펫을 바꾼다(고양이 알).
    now = DateTime(2026, 12, 9, 10);
    c.state.owned.add(AppController.eggKey(Species.cat));
    await c.switchPet(Species.cat);
    await c.renamePet('구름');
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 20));
    await c.stop();
    await c.achieveGoal();
    final g = c.doneGoals.single;
    expect(g.goal, '영어 단어 1000개');
    expect(g.since, '2026-12-07');
    expect(g.day, '2026-12-09');
    expect(g.span, 3);
    expect(g.minutes, 60);
    expect(g.days, 1);
    expect(g.top, '학습');
    expect([for (final p in g.pets) p.name], ['콩이', '구름']);
    // 집에는 걸지 않고 명예의 전당에만 남는다.
    expect(c.state.wall.values.any((v) => v.startsWith('done#')), isFalse);
    // 두 번 눌러도 한 번만.
    await c.achieveGoal();
    expect(c.doneGoals.length, 1);
    // 저장해도 남는다.
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.goalsDone.single['pets'], contains('구름'));
    expect(again.petLog.length, 2);
    // 새 다짐은 새 시작일.
    now = DateTime(2026, 12, 10, 10);
    await c.updateGoal('매일 달리기');
    expect(c.state.goalSince, '2026-12-10');
  });

  test('예전 저장본은 다짐 시작일과 펫 기록을 어림해 채운다', () async {
    final st = AppState(goal: '옛 목표', species: Species.cat, petName: '나비', petSince: '2026-12-01');
    final storage = MemoryStorage();
    await storage.save(st);
    final c = AppController(storage: storage, clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    expect(c.state.goalSince, '2026-12-01');
    expect(c.state.petLog.single['name'], '나비');
  });

  test('예전 저장본은 다짐 액자를 새 자리로, 화분을 비켜 트로피 자리를 만든다', () async {
    // 화분을 비키는 것은 예전 처음 배치(화분 15칸)로 저장된 집의 일이라 그 배치를 그대로 적는다.
    final old = [
      HousePlacement(itemId: 'desk_wood', x: 21, y: 17),
      HousePlacement(itemId: 'plant', x: 15, y: 17),
    ];
    final st = AppState(goal: '옛 목표', species: Species.cat, petName: '나비', wall: {'h6-18': 'motto_wood'}, owned: {'mottoInit'}, house: old);
    final storage = MemoryStorage();
    await storage.save(st);
    final c = AppController(storage: storage, clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    expect({for (final e in c.state.wall.entries) if (e.value != houseWindowId) e.key: e.value}, {mottoSlotId: 'motto_wood'});
    final plant = c.state.house.firstWhere((p) => p.itemId == 'plant');
    expect((plant.x, plant.y), (23, 22));
  });

  testWidgets('도감 탭에서 명예의 전당을 볼 수 있다', (tester) async {
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '영어 단어 1000개', species: Species.sprout, petName: '콩이');
    await c.setTutorialDone(true);
    await c.markEntered();
    await c.achieveGoal();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('앨범'));
    await tester.pump(const Duration(milliseconds: 500));
    // 옆으로 밀어서 넘긴다.
    await tester.drag(find.byKey(const Key('albumPager')), const Offset(-500, 0));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('doneCard-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('album-0')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('dexCount')), findsOneWidget);
    await tester.tap(find.byKey(const Key('album-1')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('콩이'), findsWidgets);
  });
}
