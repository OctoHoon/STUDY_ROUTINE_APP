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

  test('기록 없이 다 했어요: 달성으로는 치지만 보너스는 5분을 채운 뒤 한 번', () async {
    final t = await add(60);
    final r = await c.markDoneEarly(t.id);
    expect(c.taskDoneToday(t.id), isTrue);
    expect((r!.bonusSeeds, r.perfectDaySeeds), (0, 0));
    expect(wallet(), (0, 0));
    final s = await record(t, 5);
    expect(s.reward.goalBonusSeeds, 1 + Rules.goalBonusFor(60));
    expect(s.perfectDaySeeds, Rules.perfectDaySeedsFor(60));
    final more = await record(t, 60);
    expect((more.reward.goalBonusSeeds, more.perfectDaySeeds), (0, 0));
  });

  test('누르기만 한 할 일이 섞이면 완벽한 하루가 아니다', () async {
    final a = await add(60), b = await add(20);
    await c.markDoneEarly(b.id);
    expect((await record(a, 60)).perfectDaySeeds, 0);
    expect((await record(b, 5)).perfectDaySeeds, Rules.perfectDaySeedsFor(80));
  });

  test('다 했어요 뒤 더 해서 목표를 넘겨도 목표 보너스는 한 번', () async {
    final t = await add(60);
    await add(60);
    await record(t, 10);
    expect((await c.markDoneEarly(t.id))!.bonusSeeds, greaterThan(0));
    expect((await record(t, 60)).reward.goalBonusSeeds, 0);
  });

  test('목표 시간을 올려 다시 넘겨도 목표 보너스는 한 번', () async {
    final t = await add(20);
    expect((await record(t, 20)).reward.goalBonusSeeds, greaterThan(0));
    await c.updateTask(t.id, targetMinutes: 25);
    expect((await record(t, 5)).reward.goalBonusSeeds, 0);
  });

  test('다 끝낸 뒤 새 할 일을 끝내도 완벽한 하루는 하루 한 번, 다음 날엔 다시', () async {
    final a = await add(60);
    expect((await record(a, 60)).perfectDaySeeds, greaterThan(0));
    final b = await add(20);
    expect((await record(b, 20)).perfectDaySeeds, 0);
    now = now.add(const Duration(days: 1));
    await record(a, 60);
    final r = await record(b, 20);
    expect(r.reward.goalBonusSeeds, greaterThan(0));
    expect(r.perfectDaySeeds, greaterThan(0));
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
    expect((r!.reward.seeds, r.perfectDaySeeds), (180, 0));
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
    expect(c.goalBonusPaidToday(t.id), isTrue);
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
    final r = await record(c.taskById(t.id)!, 5);
    expect((r.reward.goalBonusSeeds, r.perfectDaySeeds), (0, 0));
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
    expect(seen, {(7500 / (270 * 5 / 7).round()).ceil()});
  });
}
