import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  late DateTime now;
  late MemoryStorage storage;
  late AppController c;

  setUp(() async {
    now = DateTime(2026, 12, 7, 9);
    storage = MemoryStorage();
    c = AppController(storage: storage, clock: () => now);
    await c.load();
    await c.onboard(goal: '합격하기', species: Species.rabbit, petName: '');
  });

  test('시작하면 기본 할 일 2개와 종 이름이 들어간다', () {
    expect(c.state.tasks.length, 2);
    expect(c.state.petName, '토끼');
  });

  test('기록 → 보상 → 출석 도장', () async {
    final task = c.state.tasks.first; // 공부하기 90분
    await c.start(task.id);
    now = now.add(const Duration(minutes: 30));
    final r = await c.stop();
    expect(r!.reward.creditedMinutes, 30);
    expect(r.attendanceSeeds, 10);
    expect(c.state.seeds, 40);
    expect(c.state.sunshine, 30);
    expect(c.state.stamps, {'2026-12-07'});

    // 같은 날 두 번째 기록은 출석 보너스가 없다. 목표 90분을 넘기면 보너스.
    await c.start(task.id);
    now = now.add(const Duration(minutes: 60));
    final r2 = await c.stop();
    expect(r2!.attendanceSeeds, 0);
    expect(r2.reward.goalBonusSeeds, 18);
  });

  test('앱을 다시 열어도 진행 중인 기록이 이어진다', () async {
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 42));
    final reopened = AppController(storage: storage, clock: () => now);
    await reopened.load();
    expect(reopened.activeElapsed.inMinutes, 42);
  });

  test('3일 넘게 쉬었다 오면 복귀 선물', () async {
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 10));
    await c.stop();
    now = now.add(const Duration(days: 4));
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 10));
    final r = await c.stop();
    expect(r!.welcomeBackSeeds, 30);
  });

  test('7일 연속 출석 보너스, 휴가일은 연속을 끊지 않는다', () async {
    StopResult? last;
    for (var d = 0; d < 7; d++) {
      if (d == 3) {
        await c.toggleVacation(now);
      } else {
        await c.start(c.state.tasks.first.id);
        now = now.add(const Duration(minutes: 10));
        last = await c.stop();
      }
      now = DateTime(now.year, now.month, now.day + 1, 9);
    }
    expect(c.streakEndingOn(DateTime(2026, 12, 13)), 6);
    expect(last!.streakSeeds, 0);

    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 10));
    final r = await c.stop();
    expect(r!.streakSeeds, 50);
  });

  test('휴가는 한 달 2일까지', () async {
    expect(await c.toggleVacation(DateTime(2026, 12, 10)), true);
    expect(await c.toggleVacation(DateTime(2026, 12, 11)), true);
    expect(await c.toggleVacation(DateTime(2026, 12, 12)), false);
  });

  test('3시간 확인에 응답하지 않으면 그 시각까지만 인정', () async {
    final start = now;
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(hours: 5));
    final r = await c.stop(endAt: start.add(const Duration(minutes: 180)));
    expect(r!.reward.creditedMinutes, 180);
  });

  test('JSON 저장과 복원', () async {
    await c.addTask('독서', TaskCategory.hobby, 30);
    final s = AppState.fromJsonString(c.state.toJsonString());
    expect(s.tasks.last.title, '독서');
    expect(s.species, Species.rabbit);
  });

  test('청소년이 되는 순간 많이 기록한 분류로 갈래가 정해진다', () async {
    final study = c.state.tasks[0];
    final stretch = c.state.tasks[1];
    c.state.sessions.add(SessionRecord(
        taskId: stretch.id,
        start: DateTime(2026, 12, 1, 9),
        end: DateTime(2026, 12, 1, 10),
        creditedMinutes: 60,
        seeds: 60));
    c.state.sunshine = 2990; // 토끼 청소년 기준 3000 직전
    await c.start(study.id);
    now = now.add(const Duration(minutes: 20));
    final r = await c.stop();
    expect(r!.stageAfter, 3);
    expect(r.newBranch, TaskCategory.exercise); // 운동 60분 > 학습 20분
    expect(c.state.branch, TaskCategory.exercise);

    // 한 번 정해진 갈래는 바뀌지 않는다.
    await c.start(study.id);
    now = now.add(const Duration(minutes: 120));
    final r2 = await c.stop();
    expect(r2!.newBranch, isNull);
    expect(c.state.branch, TaskCategory.exercise);
  });

  test('상점: 씨앗으로 가구를 사고, 겹치지 않게 놓고, 돌리고, 넣는다', () async {
    expect(c.state.placements.length, 6); // 기본 배치
    expect(c.owns('bed_cloud'), isFalse);
    c.state.seeds = 700;
    expect(await c.buy('bed_cloud'), isTrue);
    expect(c.state.seeds, 20);
    expect(await c.buy('bed_canopy'), isFalse); // 씨앗 부족
    expect(await c.buy('bed_cloud'), isFalse); // 이미 있음

    // 기본 침대(4,3)~(5,4)와 겹치는 자리는 안 된다.
    expect(await c.place('bed_cloud', 5, 4), isFalse);
    expect(await c.place('bed_cloud', 5, 4), isFalse);
    // 방 밖도 안 된다.
    expect(await c.place('bed_cloud', 6, 0), isFalse);
    await c.putAway('bed_quilt');
    expect(await c.place('bed_cloud', 5, 4), isTrue);
    // 러그는 가구와 겹쳐도 된다(바닥에 깔림).
    expect(await c.place('rug_round', 4, 3), isTrue);

    // 1x2 가구를 돌리면 2x1이 된다.
    final tm = c.placementOf('treadmill')!;
    expect((tm.w, tm.h), (1, 2));
    expect(await c.rotate('treadmill'), isTrue);
    expect((tm.w, tm.h), (2, 1));

    // 저장했다 다시 읽어도 그대로.
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.owned, contains('bed_cloud'));
    expect(again.placements.map((p) => p.itemId), contains('bed_cloud'));
    expect(again.placements.firstWhere((p) => p.itemId == 'treadmill').flipped, isTrue);
  });

  test('상점 이전 저장본은 기본 가구와 기본 배치를 받는다', () {
    final old = AppState.fromJsonString('{"v":1,"goal":"g","species":"cat","seeds":10}');
    expect(old.placements.length, 6);
    expect(old.owned, contains('desk_wood'));
  });

  test('시험용: 종·단계 바꾸기, 씨앗 넣기, 가구 모두 갖기', () async {
    await c.setTestMode(true);
    await c.debugSetPet(Species.cat, 3);
    expect(c.state.species, Species.cat);
    expect(c.stage, 3);
    expect(c.state.branch, isNotNull);
    await c.debugSetPet(Species.rabbit, 0);
    expect(c.stage, 0);
    expect(c.state.branch, isNull);
    await c.debugAddSeeds(10000);
    expect(c.state.seeds, greaterThanOrEqualTo(10000));
    await c.debugOwnAll();
    expect(c.owns('bed_canopy'), isTrue);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.testMode, isTrue);
  });

  test('24시간 시계: 실제 기록 시간대와 지금 기록 중인 시간이 들어간다', () async {
    final task = c.state.tasks.first;
    await c.start(task.id); // 9:00
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    now = DateTime(2026, 12, 7, 14);
    await c.start(task.id);
    now = DateTime(2026, 12, 7, 14, 15);
    final blocks = c.timeBlocksOn('2026-12-07', withActive: true);
    expect(blocks.length, 2);
    expect(blocks[0].$1, DateTime(2026, 12, 7, 9));
    expect(blocks[0].$2, DateTime(2026, 12, 7, 9, 30));
    expect(blocks[0].$3, TaskCategory.study);
    expect(blocks[1].$4, isTrue);
    expect(c.timeBlocksOn('2026-12-07').length, 1);
  });
}
