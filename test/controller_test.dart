import 'package:haru_sprout/domain/furniture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/house.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/rules.dart';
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

  test('백업 파일로 내보낸 뒤 새로 깐 앱에서 그대로 되살린다', () async {
    final task = c.state.tasks.first;
    await c.start(task.id);
    now = now.add(const Duration(minutes: 40));
    await c.stop();
    await c.start(task.id); // 진행 중 기록은 백업에서 되살리지 않는다.
    final text = c.exportBackup();

    final c2 = AppController(storage: MemoryStorage(), clock: () => now);
    await c2.load();
    expect(c2.readBackup('{"hello":1}'), isNull);
    expect(c2.readBackup('그냥 글'), isNull);
    final info = c2.readBackup(text)!;
    expect(info.minutes, 40);
    expect(info.pet, contains('토끼'));
    await c2.restoreBackup(info);
    expect(c2.state.seeds, c.state.seeds);
    expect(c2.state.sessions.length, 1);
    expect(c2.state.active, isNull);
    expect(c2.state.goal, '합격하기');
  });

  test('알 상점 기간: 매일 목표를 채울 때 기준, 이름 바꾸기는 8자까지', () async {
    // 기본 할 일 90분+20분 → 110분의 햇살 85(1시간 뒤로는 절반) + 목표 보너스 22의 85/110 = 17 + 완벽한 하루 55 + 출석 도장 60 = 217.
    expect(c.dailySunshineAtGoal, 217);
    expect(c.daysToAdult(Species.rabbit), (7500 / 217).ceil());
    expect(c.growTimeLabel(Species.rabbit), '약 5주');
    expect(c.growTimeLabel(Species.octopus), '약 2개월');
    await c.renamePet('아주아주아주긴이름이에요');
    expect(c.state.petName!.length, 8);
  });

  test('시작하면 기본 할 일 2개와 종 이름이 들어간다', () {
    expect(c.state.tasks.length, 2);
    expect(c.state.petName, '토끼');
  });

  test('오늘 할 일 목표를 모두 채우면 완벽한 하루 보너스는 마감 때 한 번 준다', () async {
    final a = c.state.tasks[0], b = c.state.tasks[1]; // 90분, 20분
    await c.start(b.id);
    now = now.add(Duration(minutes: b.targetMinutes));
    final r1 = await c.stop();
    expect(r1, isNotNull);
    expect(c.perfectReadyToday, isNull);
    await c.start(a.id);
    now = now.add(Duration(minutes: a.targetMinutes));
    final sun = c.state.sunshine;
    await c.stop();
    expect(c.perfectReadyToday, (100, 55));
    expect(c.state.sunshine - sun, 65 + 14); // 20분 뒤의 90분: 40 + 25
    expect((await c.closeDay())!.perfectSeeds, 100);
    expect(c.state.sunshine - sun, 65 + 14 + 55 + 60);
    await c.start(a.id);
    now = now.add(const Duration(minutes: 10));
    await c.stop();
    expect(await c.closeDay(), isNull);
  });

  test('기록 → 보상, 하루 마감 때 한 줄 일기와 출석 도장', () async {
    final task = c.state.tasks.first; // 공부하기 90분
    expect(c.canStampToday, isFalse);
    await c.start(task.id);
    now = now.add(const Duration(minutes: 30));
    final r = await c.stop();
    expect(r!.reward.creditedMinutes, 30);
    expect(c.state.seeds, 30);
    expect(c.state.sunshine, 30);
    expect(c.state.stamps, isEmpty); // 도장은 마감 때 찍는다.

    // 목표 90분을 넘기면 보너스.
    await c.start(task.id);
    now = now.add(const Duration(minutes: 60));
    final r2 = await c.stop();
    expect(r2!.reward.goalBonusSeeds, 18);

    final seeds = c.state.seeds;
    final s = await c.closeDay(note: '  영어 끝!  ');
    expect(s!.attendanceSeeds, 10);
    expect(s.streak, 1);
    expect(c.state.seeds, seeds + 10);
    expect(c.state.stamps, {'2026-12-07'});
    expect(c.noteOn('2026-12-07'), '영어 끝!');
    // 두 번 찍을 수는 없고, 일기만 고친다.
    expect(await c.closeDay(note: ''), isNull);
    expect(c.noteOn('2026-12-07'), '');
  });

  test('마감을 잊은 날은 다음에 앱을 열 때 도장을 대신 찍어 준다', () async {
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 20));
    await c.stop();
    now = DateTime(2026, 12, 8, 9);
    final reopened = AppController(storage: storage, clock: () => now);
    await reopened.load();
    expect(reopened.autoStamped.single.day, '2026-12-07');
    expect(reopened.state.stamps, {'2026-12-07'});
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

  test('연속 출석 고비(3·7일) 보너스, 휴가일은 연속을 끊지 않는다', () async {
    final results = <StampResult>[];
    for (var d = 0; d < 8; d++) {
      if (d == 3) {
        await c.toggleVacation(now);
      } else {
        await c.start(c.state.tasks.first.id);
        now = now.add(const Duration(minutes: 10));
        await c.stop();
        results.add((await c.closeDay())!);
      }
      now = DateTime(now.year, now.month, now.day + 1, 9);
    }
    expect(results.map((r) => r.streak), [1, 2, 3, 4, 5, 6, 7]);
    expect(results[2].streakSeeds, 20); // 3일 고비
    expect(results[2].milestone, isTrue);
    expect(results[3].streakSeeds, 0);
    expect(results[6].streakSeeds, 50); // 7일 고비
    expect(Rules.streakBonusFor(21), 50); // 고비가 아닌 7의 배수
  });

  test('휴가는 횟수 제한 없음, 출석을 끊지 않지만 더하지도 않는다', () async {
    for (var d = 1; d <= 10; d++) {
      expect(await c.toggleVacation(DateTime(2026, 12, d)), true);
    }
    expect(c.vacationsUsedInMonth(DateTime(2026, 12, 1)), 10);
    expect(c.streakEndingOn(DateTime(2026, 12, 10)), 0);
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

  test('집: 씨앗으로 가구를 사고, 겹치지 않게 놓고, 뒤집고, 넣고, 방을 연다', () async {
    expect(c.state.house.length, 6); // 기본 배치
    expect(c.state.rooms, {startRoomId});
    expect(c.owns('bed_cloud'), isFalse);
    c.state.seeds = 700;
    expect(await c.buy('bed_cloud'), isTrue);
    expect(c.state.seeds, 20);
    expect(await c.buy('bed_canopy'), isFalse); // 씨앗 부족
    expect(await c.buy('bed_cloud'), isFalse); // 이미 있음

    // 기본 침대(23,22)~(27,24)와 겹치는 자리는 안 된다.
    expect(await c.place('bed_cloud', 23, 22), isFalse);
    // 아직 안 지은 방(공부방)도 안 된다.
    expect(await c.place('bed_cloud', 16, 6), isFalse);
    // 문 앞(13,21)도 막지 않는다.
    expect(await c.place('bed_cloud', 13, 21), isFalse);
    await c.putAway('bed_quilt');
    expect(await c.place('bed_cloud', 23, 22), isTrue);
    // 러그는 가구와 겹쳐도 된다(바닥에 깔림).
    expect(await c.place('rug_round', 23, 22), isTrue);
    expect(await c.rotate('treadmill'), isTrue);

    // 방 붙이기: 정해진 순서(침실 → 부엌 → 공부방)로만, 씨앗이 모자라면 안 된다.
    expect(houseNextRoom(c.state.rooms)?.id, 4);
    expect(await c.buyRoom(4), isFalse);
    c.state.seeds = 3000;
    expect(await c.buyRoom(1), isFalse); // 공부방은 아직 차례가 아님
    expect(await c.buyRoom(4), isTrue);
    expect(c.state.seeds, 2000);
    expect(houseNextRoom(c.state.rooms)?.id, 2);
    expect(houseStageOf(c.state.rooms), 1);
    expect(await c.place('bed_canopy', 32, 20), isFalse); // 안 산 가구
    expect(await c.place('bookshelf', 32, 20), isTrue);
    // 거실과 새 침실 사이 문으로 걸어갈 수 있다.
    expect(c.houseMap.path((19, 18), (34, 21)), isNotNull);

    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.owned, contains('bed_cloud'));
    expect(again.house.map((p) => p.itemId), contains('bed_cloud'));
    expect(again.house.firstWhere((p) => p.itemId == 'treadmill').flipped, isTrue);
    expect(again.rooms, {startRoomId, 4});
  });

  test('예전 집 저장본: 연 방 수만큼 순서대로 붙이고, 넘친 방 값은 돌려주고, 못 놓는 가구는 넣는다', () async {
    final old = AppState.fromJsonString(c.state.toJsonString());
    old.owned.remove('remodelInit');
    old.rooms.addAll({1, 5, 0, oldYardRoomId});
    old.seeds = 0;
    old.house.add(HousePlacement(itemId: 'bookshelf', x: 5, y: 15)); // 예전 침실 자리 벽지 줄
    final st = MemoryStorage();
    await st.save(old);
    final c2 = AppController(storage: st, clock: () => now);
    await c2.load();
    // 12-19 운동방도 지을 수 있게 되어 4개 모두 순서대로 지어 준다(돌려줄 값 없음).
    expect(c2.state.rooms, {startRoomId, 4, 2, 1, 5});
    expect(c2.state.seeds, 0);
    expect(c2.state.house.where((p) => p.itemId == 'bookshelf' && p.x == 5), isEmpty);
    await c2.load();
    expect(c2.state.seeds, 0); // 한 번만
  });

  test('칸을 24px로 줄인 뒤 예전 배치: 겹치는 가구는 가까운 빈자리로, 시점은 저장된다', () async {
    final old = AppState.fromJsonString(c.state.toJsonString());
    old.owned.remove('tile24');
    // 32px 시절엔 붙어 있던 책상 둘(3칸씩) → 이제 4칸이라 겹친다.
    old.owned.addAll(['desk_pink']);
    old.house
      ..clear()
      ..add(HousePlacement(itemId: 'desk_wood', x: 14, y: 17))
      ..add(HousePlacement(itemId: 'desk_pink', x: 17, y: 17));
    old.houseCam = 'free';
    final storage = MemoryStorage();
    await storage.save(old);
    final c2 = AppController(storage: storage, clock: () => DateTime(2026, 12, 7, 9));
    await c2.load();
    expect(c2.state.house.length, 2);
    for (final p in c2.state.house) {
      expect(c2.houseMap.canPlace(p, ignore: p), isTrue, reason: p.itemId);
    }
    expect(c2.state.houseCam, 'free');
  });

  test('아직 안 지은 방 쪽 문 앞에도 가구를 놓고, 방을 지으면 문 앞 가구는 비켜 준다', () async {
    // 거실 오른쪽 끝(28,20)은 침실 문 앞이지만 침실이 없으면 그냥 바닥이다.
    expect(await c.place('plant', 27, 20), isTrue);
    c.state.seeds = 1000;
    expect(await c.buyRoom(4), isTrue);
    final plant = c.placementOf('plant');
    if (plant != null) expect(plant.tiles.any((t) => t == (28, 20) || t == (28, 21)), isFalse);
    expect(c.houseMap.path((20, 20), (34, 21)), isNotNull);
  });

    test('집 가구 돌리기: 책상은 앞·뒤만, 책장은 네 방향, 침대는 세로로도 놓인다', () async {
    final desk = c.placementOf('desk_wood')!;
    expect((desk.w, desk.h), (4, 1));
    expect(await c.rotate('desk_wood'), isTrue);
    expect(desk.back, isTrue);
    expect((desk.w, desk.h), (4, 1));
    expect(desk.artId, 'desk_wood_back');
    expect(await c.rotate('desk_wood'), isTrue);
    expect(desk.rot, 0);
    // 예전에 옆으로 놓은 책상은 불러올 때 앞으로.
    expect(HousePlacement.fromJson({'id': 'desk_wood', 'x': 0, 'y': 0, 'r': 1})!.rot, 0);
    // 놓인 칸이 겹치지 않는다.
    for (final p in c.state.house) {
      expect(c.houseMap.canPlace(p, ignore: p), isTrue, reason: p.itemId);
    }

    // 침대를 세로로: 5×3 → 3×5.
    await c.putAway('treadmill');
    expect(await c.place('bed_quilt', 14, 19), isTrue);
    expect(await c.rotate('bed_quilt'), isTrue);
    final bed = c.placementOf('bed_quilt')!;
    expect(bed.artId, 'bed_quilt_front');
    expect((bed.w, bed.h), (3, 5));
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.house.firstWhere((p) => p.itemId == 'bed_quilt').rot, 1);
    // 화분은 좌우 뒤집기만.
    expect(await c.rotate('plant'), isTrue);
    expect(c.placementOf('plant')!.flipped, isTrue);
    expect(await c.rotate('plant'), isTrue);
    expect(c.placementOf('plant')!.flipped, isFalse);
  });

  test('방 테마: 사면 바로 바뀌고, 가진 테마끼리는 공짜로 바꾼다', () async {
    expect(c.roomTheme.id, 'basic');
    c.state.seeds = 2100;
    expect(await c.buyTheme('wizard'), isFalse); // 3000 필요
    expect(await c.applyTheme('farm'), isFalse); // 아직 없음
    expect(await c.buyTheme('farm'), isTrue);
    expect(c.state.seeds, 100);
    expect(c.roomTheme.id, 'farm');
    expect(await c.applyTheme('basic'), isTrue);
    expect(await c.applyTheme('farm'), isTrue);
    expect(c.state.seeds, 100);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.room, 'farm');
    expect(again.owned, contains('theme_farm'));
    expect(again.roomThemes, {startRoomId: 'farm'});

    // 한 번 산 테마는 다른 방에도 공짜로 바른다. 안 연 방은 안 된다.
    expect(await c.applyTheme('farm', roomId: 1), isFalse);
    c.state.rooms.add(1);
    expect(await c.applyTheme('farm', roomId: 1), isTrue);
    expect(await c.applyTheme('basic', roomId: startRoomId), isTrue);
    expect(c.state.seeds, 100);
    expect(c.themeOfRoom(1), 'farm');
    expect(c.themeOfRoom(startRoomId), 'basic');
    final again2 = AppState.fromJsonString(c.state.toJsonString());
    expect(again2.roomThemes, {1: 'farm'});
  });

  test('벽지·바닥은 방마다 따로 사서 바른다, 세트를 샀으면 둘 다 가진다', () async {
    c.state.seeds = 3000;
    final brick = houseSkinById('wp_brick', floor: false)!;
    expect(await c.buySkin('wp_brick', floor: false), isTrue);
    expect(c.state.seeds, 3000 - brick.price);
    expect(c.themeOfRoom(startRoomId), 'wp_brick');
    expect(c.floorOfRoom(startRoomId), 'basic');
    expect(await c.applySkin('fl_herring', floor: true), isFalse); // 아직 없음
    expect(await c.buySkin('fl_bath_hex', floor: true), isTrue);
    expect(c.floorOfRoom(startRoomId), 'fl_bath_hex');
    expect(c.themeOfRoom(startRoomId), 'wp_brick');
    // 세트 테마를 산 사람은 그 벽지·바닥을 따로 공짜로 바른다.
    c.state.owned.add('theme_farm');
    final seeds = c.state.seeds;
    expect(await c.applySkin('farm', floor: true), isTrue);
    expect(c.state.seeds, seeds);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.roomThemes, {startRoomId: 'wp_brick'});
    expect(again.roomFloors, {startRoomId: 'farm'});
    // 예전 저장본(바닥 칸이 없던 때)은 테마가 바닥에도 바른 그대로.
    final old = AppState.fromJsonString('{"v":1,"goal":"g","species":"cat","roomThemes":{"6":"snow"}}');
    expect(old.roomFloors, {6: 'snow'});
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
  test('하루는 새벽 4시에 바뀐다: 밤샘 기록은 전날, 시계는 0~4시 자리에', () async {
    final task = c.state.tasks.first;
    now = DateTime(2026, 12, 7, 23, 30);
    await c.start(task.id);
    now = DateTime(2026, 12, 8, 1, 0); // 자정을 넘겨 끝냄
    await c.stop();
    expect(c.todayKey, '2026-12-07'); // 새벽 1시는 아직 7일
    expect(c.creditedOn('2026-12-07'), 90);
    final blocks = c.timeBlocksOn('2026-12-07');
    expect(blocks.single.$2, DateTime(2026, 12, 8, 1));
    now = DateTime(2026, 12, 8, 4, 1);
    expect(c.todayKey, '2026-12-08');
    expect(c.creditedToday, 0);
  });

  test('휴가는 못 한 날로 치지 않고, 하루 빠지면 살짝 시무룩', () async {
    final task = c.state.tasks.first;
    await c.start(task.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    now = DateTime(2026, 12, 9, 9); // 8일을 건너뜀
    expect(c.mood.name, 'missedYou');
    await c.toggleVacation(DateTime(2026, 12, 8));
    expect(c.mood.name, 'normal');
  });

  test('기록 내보내기 CSV와 알림 설정 저장', () async {
    final task = c.state.tasks.first;
    await c.start(task.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    await c.setNote(c.todayKey, '첫 날, "잘했다"');
    final csv = c.exportCsv();
    expect(csv, contains('2026-12-07,09:00,09:30'));
    expect(csv, contains('"첫 날, ""잘했다"""'));
    await c.setReminder(on: false, minutes: 22 * 60);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.reminderOn, isFalse);
    expect(again.reminderMinutes, 22 * 60);
  });

  test('난이도는 어른까지 시간으로', () {
    expect(Species.rabbit.hoursToAdult, 125);
    expect(Species.octopus.hoursToAdult, 250);
    expect(Species.timeForSunshine(45), '45분');
    expect(Species.timeForSunshine(61), '약 2시간');
  });
  test('도감: 키운 종은 가장 높은 단계로 남고, 내려가지 않는다', () async {
    expect(c.dexStage(Species.rabbit), 0);
    expect(c.dexStage(Species.cat), isNull);
    await c.debugSetPet(Species.rabbit, 3);
    expect(c.dexStage(Species.rabbit), 3);
    await c.debugSetPet(Species.cat, 1);
    expect(c.dexStage(Species.rabbit), 3);
    expect(c.dexStage(Species.cat), 1);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.dex, {'rabbit': 3, 'cat': 1});
  });
  test('간식: 씨앗의 1/3 햇살, 하루 3번까지', () async {
    c.state.seeds = 1000;
    final r = await c.feed('fishbun');
    expect(r!.snack.sunshine, 40);
    expect(c.state.seeds, 880);
    expect(c.state.sunshine, 40);
    await c.feed('cookie');
    await c.feed('cookie');
    expect(c.snacksLeftToday, 0);
    expect(await c.feed('cookie'), isNull);
    now = now.add(const Duration(days: 1));
    expect(c.snacksLeftToday, 3);
    c.state.seeds = 10;
    expect(await c.feed('melon'), isNull);
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.snackLog['2026-12-07'], 3);
  });

  test('무료 간식: 씨앗 없이 하루 한 번, 3번 한도와 따로', () async {
    c.state.seeds = 0;
    final r = await c.feed('sprout_biscuit');
    expect(r!.snack.sunshine, 10);
    expect(c.state.seeds, 0);
    expect(c.snacksLeftToday, 3);
    expect(c.freeSnackReady, isFalse);
    expect(await c.feed('sprout_biscuit'), isNull);
    expect(AppState.fromJsonString(c.state.toJsonString()).freeSnackDay, c.todayKey);
    now = now.add(const Duration(days: 1));
    expect(c.freeSnackReady, isTrue);
  });

  test('장기 알: 매일 목표면 약 1년, 작은 변화 12번마다 씨앗', () async {
    expect(Species.star.isLong, isTrue);
    expect(c.daysToAdult(Species.star), inInclusiveRange(330, 460));
    expect(Species.star.longStepFor(7499), 0);
    expect(Species.star.longStepFor(7500), 1);
    expect(Species.star.longStepFor(999999), 12);
    c.state.species = Species.star;
    c.state.sunshine = 7480;
    final seeds = c.state.seeds;
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 30));
    final r = await c.stop();
    expect(r!.longStep, 1);
    expect(c.state.seeds - seeds, r.reward.seeds + r.attendanceSeeds + r.streakSeeds + r.welcomeBackSeeds + 200);
    expect(c.takeGreeting(), contains('1/12'));
  });

  test('뽀모도로: 25분 집중 뒤 5분 쉬기는 기록 시간에서 빠진다', () async {
    final task = c.state.tasks.first;
    await c.start(task.id);
    await c.setPomodoro(true);
    now = now.add(const Duration(minutes: 24));
    expect(await c.pomodoroTick(), isNull);
    expect(c.pomodoroLeft, const Duration(minutes: 1));
    now = now.add(const Duration(minutes: 1));
    expect(await c.pomodoroTick(), 'break');
    expect(c.onBreak, isTrue);
    now = now.add(const Duration(minutes: 3));
    expect(c.activeElapsed, const Duration(minutes: 25)); // 쉬는 중엔 안 늘어남
    now = now.add(const Duration(minutes: 2));
    expect(await c.pomodoroTick(), 'focus');
    expect(c.onBreak, isFalse);
    now = now.add(const Duration(minutes: 10));
    expect(c.activeElapsed, const Duration(minutes: 35));
    expect(await c.pomodoroTick(), isNull);
    expect(c.pomodoroLeft, const Duration(minutes: 15));
    // 두 번째 쉬기는 건너뛰기
    now = now.add(const Duration(minutes: 15));
    expect(await c.pomodoroTick(), 'break');
    now = now.add(const Duration(minutes: 1));
    await c.skipBreak();
    expect(c.onBreak, isFalse);
    now = now.add(const Duration(minutes: 5));
    final r = await c.stop();
    expect(r, isNotNull);
    expect(c.state.sessions.last.creditedMinutes, 55);
  });

  test('기록 중 소리 고르기는 저장된다', () async {
    await c.setMusic(sound: 'rain');
    final c2 = AppController(storage: storage, clock: () => now);
    await c2.load();
    expect(c2.state.focusSound, 'rain');
  });

  test('거실을 넓히기 전 저장본: 가구는 가로로 밀고, 창문은 새 창문 자리로 옮긴다', () async {
    final old = AppState.fromJsonString(c.state.toJsonString());
    old.rooms.add(4);
    old.house
      ..clear()
      ..addAll([
        HousePlacement(itemId: 'desk_wood', x: 19, y: 17),
        HousePlacement(itemId: 'bed_quilt', x: 28, y: 22),
      ]);
    old.wall
      ..clear()
      ..addAll({'h6-16': 'win_house', 'h4-30': 'win_house'});
    final json = old.toJsonString().replaceAll('"house4"', '"house3"');
    final st = MemoryStorage()..saved = AppState.fromJsonString(json);
    final c2 = AppController(storage: st, clock: () => now);
    await c2.load();
    expect(c2.state.house.map((p) => (p.itemId, p.x)), containsAll([('desk_wood', 21), ('bed_quilt', 32)]));
    expect(c2.state.wall['h6-${houseWindowCols(houseRoomById(6)).first}'], 'win_house');
    expect(c2.state.wall['h4-${houseWindowCols(houseRoomById(4)).first}'], 'win_house');
    await c2.load();
    expect(c2.state.house.firstWhere((p) => p.itemId == 'bed_quilt').x, 32); // 한 번만
  });

  test('기록 중 쉬기: 쉬는 시간은 기록에 안 들어간다', () async {
    final t = c.state.tasks.first;
    await c.start(t.id);
    now = now.add(const Duration(minutes: 10));
    await c.pauseActive();
    expect(c.onBreak, isTrue);
    now = now.add(const Duration(minutes: 20));
    expect(c.activeElapsed.inMinutes, 10);
    await c.resumeActive();
    now = now.add(const Duration(minutes: 5));
    expect(c.onBreak, isFalse);
    expect(c.activeElapsed.inMinutes, 15);
    await c.stop();
    final s = c.state.sessions.last;
    expect(s.creditedMinutes, 15);
    expect(s.restMinutes, 20);
    expect(SessionRecord.fromJson(s.toJson()).restMinutes, 20);
  });

  test('일찍 끝나면 다 했어요: 달성으로 치고, 보너스도 똑같이, 되돌려도 두 번 안 준다', () async {
    final t = c.state.tasks.first;
    t.targetMinutes = 60;
    // 10분만 하고 다 했어요 → 달성, 보너스도 똑같이(12-24 사용자).
    await c.start(t.id);
    now = now.add(const Duration(minutes: 10));
    final seeds0 = c.state.seeds;
    final r = await c.markDoneEarly(t.id);
    expect(r!.stopped, isNotNull);
    expect(r.bonusSeeds, greaterThan(0));
    expect(c.taskDoneToday(t.id), isTrue);
    expect(c.state.active, isNull);
    expect(c.goalCreditedToday, greaterThanOrEqualTo(60));
    expect(c.state.seeds - seeds0, r.stopped!.reward.seeds + r.bonusSeeds);
    // 되돌리고 더 한 뒤 다시 누르면 늘어난 시간만큼만 더 준다.
    await c.undoDoneEarly(t.id);
    expect(c.taskDoneToday(t.id), isFalse);
    await c.start(t.id);
    now = now.add(const Duration(minutes: 25));
    final r2 = await c.markDoneEarly(t.id);
    expect(r.bonusSeeds + r2!.bonusSeeds, (35 * 0.2).round());
    expect(AppState.fromJsonString(c.state.toJsonString()).doneEarly, contains('${c.todayKey}|${t.id}'));
    // 다른 할 일도 누르면 보너스.
    final t2 = c.state.tasks[1];
    t2.targetMinutes = 30;
    await c.start(t2.id);
    now = now.add(const Duration(minutes: 20));
    final r3 = await c.markDoneEarly(t2.id);
    expect(r3!.bonusSeeds, greaterThan(0));
  });

  test('깜빡한 기록 넣기: 오늘 안·안 겹칠 때만, 보상은 보통 기록과 같고 지우면 씨앗을 돌려놓는다', () async {
    final t = c.state.tasks.first;
    now = DateTime(2026, 12, 7, 12);
    final seeds0 = c.state.seeds;
    final (r, err) = await c.addForgotten(t.id, DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10, 40));
    expect(err, isNull);
    expect(r!.reward.creditedMinutes, 40);
    expect(c.taskCreditedToday(t.id), 40);
    expect(c.state.seeds, greaterThan(seeds0));
    // 겹치는 시간·미래·어제는 안 된다.
    expect((await c.addForgotten(t.id, DateTime(2026, 12, 7, 10, 30), DateTime(2026, 12, 7, 11))).$2, isNotNull);
    expect((await c.addForgotten(t.id, DateTime(2026, 12, 7, 12, 30), DateTime(2026, 12, 7, 13))).$2, isNotNull);
    expect((await c.addForgotten(t.id, DateTime(2026, 12, 6, 20), DateTime(2026, 12, 6, 21))).$2, isNotNull);
    // 기록 중엔 안 된다.
    await c.start(t.id);
    expect((await c.addForgotten(t.id, DateTime(2026, 12, 7, 8), DateTime(2026, 12, 7, 8, 30))).$2, isNotNull);
    await c.cancelActive();
    // 지우면 그 기록의 씨앗을 돌려놓는다.
    final s = c.state.sessions.last;
    final before = c.state.seeds;
    expect(await c.deleteSession(s), isTrue);
    expect(c.state.seeds, before - s.seeds);
    expect(c.taskCreditedToday(t.id), 0);
  });

  test('오늘 기록 고치기: 시간·할 일을 바꾸면 보상을 다시 세고, 겹치면 그대로 둔다', () async {
    final t = c.state.tasks.first;
    now = DateTime(2026, 12, 7, 15);
    await c.addForgotten(t.id, DateTime(2026, 12, 7, 10), DateTime(2026, 12, 7, 10, 30));
    await c.addForgotten(t.id, DateTime(2026, 12, 7, 12), DateTime(2026, 12, 7, 12, 20));
    final s0 = c.state.seeds;
    final first = c.sortedSessionsOn(c.todayKey).first;
    final (r, err) = await c.editSession(first, t.id, DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 9, 50));
    expect(err, isNull);
    expect(r!.reward.creditedMinutes, 50);
    expect(c.taskCreditedToday(t.id), 70);
    expect(c.state.seeds, greaterThan(s0));
    // 다른 기록과 겹치게 고치면 안 되고, 원래 기록은 남는다.
    final s1 = c.state.seeds;
    final second = c.sortedSessionsOn(c.todayKey).last;
    final (_, e2) = await c.editSession(second, t.id, DateTime(2026, 12, 7, 9, 30), DateTime(2026, 12, 7, 10));
    expect(e2, isNotNull);
    expect(c.state.seeds, s1);
    expect(c.taskCreditedToday(t.id), 70);
    expect(c.state.sessions, contains(second));
  });

  test('요일 할 일: 그 요일에만 오늘 목표에 들어가고, 저장해도 남는다', () async {
    // 2026-12-07은 월요일.
    final t = c.state.tasks.first;
    final goal0 = c.todayGoalMinutes;
    await c.updateTask(t.id, days: 1 << 1); // 화요일만
    expect(c.tasksToday.any((x) => x.id == t.id), isFalse);
    expect(c.todayGoalMinutes, lessThan(goal0 < 60 ? 61 : goal0 + 1));
    now = DateTime(2026, 12, 8, 9);
    expect(c.tasksToday.any((x) => x.id == t.id), isTrue);
    final back = AppState.fromJsonString(c.state.toJsonString());
    expect(back.tasks.first.days, 2);
    expect(back.tasks[1].days, TaskItem.everyDay);
  });

  test('할 일 누적: 여러 날 기록을 모두 더하고 날 수를 센다', () async {
    final task = c.state.tasks.first;
    await c.start(task.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    now = now.add(const Duration(days: 1));
    await c.start(task.id);
    now = now.add(const Duration(minutes: 45));
    await c.stop();
    final (m, d) = c.taskTotal(task.id);
    expect(m, 75);
    expect(d, 2);
    expect(c.taskTotal(c.state.tasks.last.id), (0, 0));
  });

  test('할 일 이름에 맞는 가구 찾기', () {
    expect(houseItemsForTitle('기타 연습'), contains('guitar'));
    expect(houseItemsForTitle('아침 달리기'), contains('treadmill'));
    expect(houseItemsForTitle('설거지'), isEmpty);
  });

  test('하루 목표는 할 일마다 자기 목표까지만 센다', () async {
    final ts = c.tasksToday.where((t) => t.targetMinutes > 0).toList();
    expect(ts.length, greaterThan(1));
    final first = ts.first;
    await c.start(first.id);
    now = now.add(Duration(minutes: c.todayGoalMinutes + 60));
    await c.stop();
    expect(c.goalCreditedToday, first.targetMinutes);
    expect(c.goalMetOn(c.todayKey), isFalse);
    for (final t in ts.skip(1)) {
      await c.markDoneEarly(t.id);
    }
    expect(c.goalMetOn(c.todayKey), isTrue);
  });
}
