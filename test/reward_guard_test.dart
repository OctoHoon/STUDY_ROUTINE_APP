import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/rules.dart';
import 'package:haru_sprout/domain/species.dart';

/// 12-24 보상 점검에서 찾은 허점이 다시 생기지 않게 지킨다.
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
    c.state.tasks.clear();
  });

  Future<TaskItem> add(int target, {int days = TaskItem.everyDay}) async {
    await c.addTask('할 일', TaskCategory.study, target, days: days);
    return c.state.tasks.last;
  }

  Future<StopResult> record(TaskItem t, int minutes) async {
    await c.start(t.id);
    now = now.add(Duration(minutes: minutes));
    final r = await c.stop();
    now = now.add(const Duration(minutes: 1));
    return r!;
  }

  (int, int) wallet() => (c.state.seeds, c.state.sunshine);

  test('목표 보너스는 기록한 시간의 20%뿐: 할 일을 쪼개도 같다', () async {
    final one = await add(60);
    final r = await record(one, 60);
    expect((r.reward.goalBonusSeeds, r.reward.goalBonusSunshine), (12, 12));
    var split = 0;
    for (var i = 0; i < 3; i++) {
      split += (await record(await add(20), 20)).reward.goalBonusSeeds;
    }
    expect(split, 12);
    // 목표를 넘겨 오래 해도 목표 시간까지만 센다.
    expect((await record(await add(20), 100)).reward.goalBonusSeeds, 4);
  });

  test('다 했어요: 달성과 똑같이 기록한 시간의 20%, 더 하면 늘어난 만큼만', () async {
    final t = await add(60);
    await record(t, 30);
    expect((await c.markDoneEarly(t.id))!.bonusSeeds, 6);
    await c.undoDoneEarly(t.id);
    expect((await c.markDoneEarly(t.id))!.bonusSeeds, 0);
    expect((await record(t, 30)).reward.goalBonusSeeds, 6);
    expect((await record(t, 30)).reward.goalBonusSeeds, 0);
  });

  test('기록 없이 다 했어요: 달성으로는 치지만 보너스는 5분을 채운 뒤', () async {
    final t = await add(60);
    expect((await c.markDoneEarly(t.id))!.bonusSeeds, 0);
    expect(c.taskDoneToday(t.id), isTrue);
    expect(c.perfectReadyToday, isNull);
    expect(await c.closeDay(), isNull);
    expect(wallet(), (0, 0));
    expect((await record(t, 10)).reward.goalBonusSeeds, 2);
    expect(c.perfectReadyToday, (60, 30));
  });

  test('모두 달성 보너스는 하루 마감 때 준다, 일찍 끝내도 똑같다', () async {
    final a = await add(60), b = await add(20);
    await record(a, 60);
    expect(c.perfectReadyToday, isNull);
    await record(b, 20);
    expect(wallet(), (96, 60 + 12 + 10 + 4)); // 1시간 뒤로는 햇살이 절반
    expect(c.perfectReadyToday, (80, 40));
    final r = await c.closeDay();
    expect((r!.stamped, r.perfectSeeds, r.perfectSunshine), (true, 80, 40));
    expect(r.totalSunshine, 60 + 40);
    expect(wallet(), (96 + 80 + 10, 86 + 40 + 60));
    expect(await c.closeDay(), isNull);
    // 마감한 뒤 새 할 일을 끝내도 하루 한 번.
    await record(await add(20), 20);
    expect(await c.closeDay(), isNull);
    now = now.add(const Duration(days: 1));
    for (final t in c.state.tasks) {
      await record(t, 10);
      await c.markDoneEarly(t.id);
    }
    expect(c.perfectReadyToday, (100, 50));
  });

  test('일찍 마감한 뒤 마저 하면 다시 마감할 때 보너스만 준다', () async {
    final a = await add(60);
    await record(a, 30);
    expect((await c.closeDay())!.perfectSeeds, 0);
    await record(a, 30);
    final r = await c.closeDay();
    expect((r!.stamped, r.attendanceSeeds, r.perfectSeeds, r.milestone), (false, 0, 60, false));
  });

  test('마감을 잊어도 다음에 열 때 챙겨 준다, 다음 날 할 일을 바꿔도 그대로', () async {
    final a = await add(60);
    await record(a, 60);
    final before = c.state.seeds;
    now = now.add(const Duration(days: 1));
    await c.addTask('새 할 일', TaskCategory.study, 200);
    final again = AppController(storage: storage, clock: () => now);
    await again.load();
    expect((again.autoStamped.single.stamped, again.autoStamped.single.perfectSeeds), (true, 60));
    expect(again.state.seeds, before + 10 + 60);
    final third = AppController(storage: storage, clock: () => now);
    await third.load();
    expect(third.autoStamped, isEmpty);
  });

  test('마감 보너스 햇살로 자라면 결과에 단계가 담긴다', () async {
    final a = await add(60);
    c.state.sunshine = 450;
    await record(a, 60); // 450 + 72
    final r = await c.closeDay(); // + 60 + 30 → 612
    expect((r!.stageBefore, r.stageAfter, r.evolved), (1, 2, true));
  });

  test('마감 뒤 기록을 지우면 보너스를 돌려놓고, 고치면 그대로 둔다', () async {
    final a = await add(60);
    await record(a, 60);
    await c.closeDay();
    final seeds = c.state.seeds;
    final s = c.state.sessions.last;
    await c.editSession(s, a.id, s.start.subtract(const Duration(minutes: 5)), s.end.subtract(const Duration(minutes: 5)));
    expect(c.state.seeds, seeds);
    await c.deleteSession(c.state.sessions.last);
    expect(c.state.seeds, 10);
    expect(c.perfectReadyToday, isNull);
  });

  test('목표 시간을 올려 다시 넘기면 늘어난 만큼만 더 준다', () async {
    final t = await add(20);
    expect((await record(t, 20)).reward.goalBonusSeeds, 4);
    await c.updateTask(t.id, targetMinutes: 30);
    expect((await record(t, 10)).reward.goalBonusSeeds, 2);
  });

  test('할 일 만들기→다 했어요→지우기를 되풀이해도 씨앗이 늘지 않는다', () async {
    for (var i = 0; i < 5; i++) {
      final t = await add(100);
      await c.markDoneEarly(t.id);
      await c.removeTask(t.id);
    }
    expect(wallet(), (0, 0));
    // 5분 기록하고 받은 보너스도 기록을 지우면 함께 돌아간다(목표를 바꾸거나 할 일을 지웠어도).
    for (final after in [(TaskItem t) => c.removeTask(t.id), (TaskItem t) => c.updateTask(t.id, targetMinutes: 240)]) {
      final t = await add(100);
      await record(t, 5);
      await c.markDoneEarly(t.id);
      await after(t);
      await c.deleteSession(c.state.sessions.last);
      expect(c.state.seeds, 0);
    }
  });

  test('씨앗을 다 쓰고 기록을 지웠다 넣어도 또 받지 못한다', () async {
    final t = await add(60);
    await record(t, 60);
    final earned = c.state.seeds;
    c.state.seeds = 0;
    final s = c.state.sessions.last;
    expect(c.refundSeedsFor(s), earned);
    await c.deleteSession(s);
    expect((c.state.seeds, c.state.seedDebt), (0, earned));
    expect(AppState.fromJsonString(c.state.toJsonString()).seedDebt, earned);
    await c.addForgotten(t.id, s.start, s.end);
    expect((c.state.seeds, c.state.seedDebt), (0, 0));
  });

  test('나눠 한 기록을 지웠다 넣어도 보너스가 겹치지 않는다', () async {
    final t = await add(60);
    await record(t, 50);
    await record(t, 10);
    final before = c.state.seeds;
    for (var i = 0; i < 2; i++) {
      final s = c.state.sessions[i];
      await c.deleteSession(s);
      await c.addForgotten(t.id, s.start, s.end);
    }
    expect(c.state.seeds, before);
  });

  test('남은 기록만으로 목표를 채우면 보너스는 그대로 둔다', () async {
    final t = await add(60);
    await record(t, 60);
    await record(t, 60);
    final before = c.state.seeds;
    await c.deleteSession(c.state.sessions.first);
    expect(c.state.seeds, before - 60);
  });

  test('안 받은 완벽한 하루는 기록을 지울 때 빼지 않는다', () async {
    final a = await add(60), b = await add(30);
    final other = await add(30);
    await record(other, 30);
    final before = c.state.seeds;
    await record(a, 60);
    await c.removeTask(b.id);
    await c.deleteSession(c.state.sessions.last);
    expect((c.state.seeds, c.state.seedDebt), (before, 0));
  });

  test('복귀 선물은 기록을 지웠다 넣어도 한 번', () async {
    final t = await add(60);
    await record(t, 5);
    now = now.add(const Duration(days: 5));
    expect((await record(t, 5)).welcomeBackSeeds, Rules.welcomeBackSeeds);
    final s = c.state.sessions.last;
    await c.deleteSession(s);
    expect((await c.addForgotten(t.id, s.start, s.end)).$1!.welcomeBackSeeds, 0);
  });

  test('다음 날 닫은 어젯밤 기록은 어제 보너스를 또 받지 않는다', () async {
    final t = await add(60);
    now = DateTime(2026, 12, 7, 19);
    await record(t, 60);
    final st = now;
    await c.start(t.id);
    now = DateTime(2026, 12, 8, 9);
    final r = await c.stop(endAt: st.add(const Duration(hours: 3)));
    expect(r!.reward.seeds, 180);
    expect((await record(t, 60)).reward.goalBonusSeeds, greaterThan(0));
  });

  test('펫을 바꾼 뒤 기록을 지우면 그때 펫의 햇살에서 뺀다', () async {
    final t = await add(60);
    await record(t, 30);
    c.state.seeds = 1000;
    await c.buyEgg(Species.cat);
    c.state.sunshine = 40;
    await c.deleteSession(c.state.sessions.last);
    expect(c.state.sunshine, 40);
    expect(c.state.parked['rabbit']!['sun'], 0);
  });

  test('기록 고치기가 실패하면 보너스 기록까지 그대로', () async {
    final t = await add(60);
    await record(t, 60);
    final before = wallet();
    final s = c.state.sessions.last;
    final (_, err) = await c.editSession(s, t.id, s.end, s.start);
    expect(err, isNotNull);
    expect(wallet(), before);
    expect(c.state.bonusLog['${c.todayKey}|${t.id}'], [12, 12]);
  });

  test('업데이트한 날 예전 저장본: 이미 받은 보너스를 또 주지 않는다', () async {
    final t = await add(60);
    await record(t, 60);
    final old = AppState.fromJsonString(c.state.toJsonString());
    old.bonusLog.clear();
    old.owned.remove('bonusLog');
    await storage.save(old);
    c = AppController(storage: storage, clock: () => now);
    await c.load();
    await c.updateTask(t.id, targetMinutes: 65);
    expect((await record(c.taskById(t.id)!, 5)).reward.goalBonusSeeds, lessThanOrEqualTo(1));
    expect(c.perfectReadyToday, isNull);
  });

  test('기록을 어떻게 나누거나 지워도 하루 햇살 합은 같다', () async {
    c.state.sunshine = 1000; // 단계 바닥(600)에 걸리지 않게
    final a = await add(0);
    await record(a, 50);
    await record(a, 100);
    await record(a, 90);
    expect(wallet(), (240, 1000 + Rules.sunshineForDay(240)));
    await c.deleteSession(c.state.sessions.first);
    expect(wallet(), (190, 1000 + Rules.sunshineForDay(190)));
    await c.deleteSession(c.state.sessions.last);
    await c.deleteSession(c.state.sessions.last);
    expect(wallet(), (0, 1000));
  });

  test('출석 도장에 햇살 60: 하루 한 번, 다 자란 펫이면 화면에 안 보인다', () async {
    final a = await add(60);
    await record(a, 5);
    expect((await c.closeDay())!.totalSunshine, 60);
    expect(c.state.sunshine, 65);
    expect(await c.closeDay(), isNull);
    now = now.add(const Duration(days: 1));
    c.state.sunshine = 8000;
    await record(a, 5);
    expect((await c.closeDay())!.totalSunshine, 0);
  });

  test('파는 장기 알도 열두 칸마다 씨앗, 지웠다 넣어도 한 번', () async {
    for (final sp in [Species.seasons, Species.dragon]) {
      final step = sp.thresholds.last ~/ 12;
      expect((sp.longStepFor(step - 1), sp.longStepFor(step), sp.longStepFor(9999999)), (0, 1, 12));
    }
    final t = await add(240);
    c.state.species = Species.dragon;
    c.state.sunshine = 8990;
    expect((await record(t, 30)).longStep, 1);
    final s = c.state.sessions.last;
    await c.deleteSession(s);
    expect(c.state.sunshine, 9000);
    expect((await c.addForgotten(t.id, s.start, s.end)).$1!.longStep, 0);
  });

  test('200일·365일 연속 출석 선물', () {
    expect(Rules.streakBonusFor(200), 700);
    expect(Rules.streakBonusFor(365), 1000);
  });

  test('다 자라는 기간은 요일과 상관없이 한 주 평균', () async {
    await add(180, days: 31);
    final seen = <int>{};
    for (var i = 0; i < 7; i++) {
      seen.add(c.daysToAdult(Species.rabbit));
      now = now.add(const Duration(days: 1));
    }
    expect(seen, {(7500 / (264 * 5 / 7).round()).ceil()});
  });
}
