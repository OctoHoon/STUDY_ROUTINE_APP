import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  late AppController c;

  setUp(() async {
    c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 15, 9));
    await c.load();
    await c.onboard(goal: '합격하기', species: Species.sprout, petName: '');
  });

  test('새싹이로 시작하면 꽃이 필 때까지 알 상점이 닫혀 있다', () async {
    expect(c.eggShopOpen, isFalse);
    c.state.seeds = 5000;
    expect(await c.buyEgg(Species.rabbit), isFalse);
    c.state.sunshine = 300; // 꽃
    await c.giveFeedbackToday(); // 저장하면서 도감 기록
    expect(c.eggShopOpen, isTrue);
  });

  test('알을 사면 새 알을 키우고, 돌아오면 자란 만큼 이어진다', () async {
    c.state
      ..sunshine = 320
      ..seeds = 1000;
    await c.giveFeedbackToday(); // 저장하면서 도감 기록
    expect(await c.buyEgg(Species.cat), isTrue);
    expect(c.state.seeds, 1000 - Species.cat.eggPrice);
    expect(c.state.species, Species.cat);
    expect(c.state.sunshine, 0);
    expect(c.state.petName, '고양이');
    expect(await c.buyEgg(Species.cat), isFalse); // 이미 있음
    c.state.sunshine = 100;
    expect(await c.switchPet(Species.sprout), isTrue);
    expect(c.state.sunshine, 320);
    expect(c.state.petName, '새싹이');
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.parked['cat']?['sun'], 100);
    expect(await c.switchPet(Species.octopus), isFalse); // 안 산 알
  });

  test('알 값: 처음 4종은 싸고 새싹이는 팔지 않는다', () {
    expect(Species.sprout.eggPrice, 0);
    expect(Species.rabbit.eggPrice, 300);
    expect(Species.octopus.eggPrice, 600);
    expect(Species.jelly.eggPrice, 2400);
  });
}
