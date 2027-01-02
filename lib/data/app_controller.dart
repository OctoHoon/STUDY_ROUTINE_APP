import 'dart:async';
import '../l10n/tr.dart';
import 'analytics.dart';
import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../domain/branch.dart';
import '../domain/events.dart';
import '../domain/fortunes.dart';
import '../domain/furniture.dart';
import '../domain/hall.dart';
import '../domain/friends.dart';
import '../domain/house.dart';
import '../domain/models.dart';
import '../domain/mood.dart';
import '../domain/snacks.dart';
import '../domain/rules.dart';
import '../domain/species.dart';
import '../domain/wall.dart';
import 'house_layout.dart';
import 'app_state.dart';
import 'storage.dart';

typedef Clock = DateTime Function();

/// 기록을 끝냈을 때 화면에 보여 줄 결과.
class FeedResult {
  FeedResult({required this.snack, required this.stageBefore, required this.stageAfter, this.newBranch});
  final Snack snack;
  final int stageBefore, stageAfter;
  final TaskCategory? newBranch;
  bool get evolved => stageAfter > stageBefore;
}

/// '다 했어요' 결과.
class EarlyDoneResult {
  const EarlyDoneResult({this.stopped, this.bonusSeeds = 0, this.bonusSunshine = 0});
  final StopResult? stopped;
  final int bonusSeeds, bonusSunshine;
}

class StopResult {
  StopResult({
    required this.reward,
    required this.rawMinutes,
    required this.attendanceSeeds,
    required this.streakSeeds,
    required this.welcomeBackSeeds,
    required this.stageBefore,
    required this.stageAfter,
    this.newBranch,
    this.longStep = 0,
  });

  /// 장기 알이 이번에 새로 지난 작은 변화 번호(없으면 0).
  final int longStep;

  final SessionReward reward;

  final int rawMinutes;
  final int attendanceSeeds;
  final int streakSeeds;
  final int welcomeBackSeeds;
  final int stageBefore;
  final int stageAfter;

  /// 이번 기록으로 갈래가 정해졌다면 그 갈래.
  final TaskCategory? newBranch;

  int get totalSeeds =>
      reward.seeds + attendanceSeeds + streakSeeds + welcomeBackSeeds;
  bool get evolved => stageAfter > stageBefore;
}

/// 하루 마감 결과: 출석 도장과, 할 일을 모두 한 날의 보너스.
class StampResult {
  StampResult({
    required this.day,
    required this.streak,
    required this.stageBefore,
    required this.stageAfter,
    this.stamped = true,
    this.attendanceSeeds = 0,
    this.streakSeeds = 0,
    this.perfectSeeds = 0,
    this.perfectSunshine = 0,
    this.totalSunshine = 0,
  });

  /// 이번에 도장을 찍었나(이미 마감한 날의 보너스만 받았으면 false).
  final bool stamped;

  /// 오늘 할 일을 모두 해서 받은 보너스.
  final int perfectSeeds, perfectSunshine;

  /// 이번 마감으로 받은 햇살(도장 + 모두 달성). 이미 다 자란 펫이면 0.
  final int totalSunshine;

  /// 보너스 햇살로 자랐으면 두 단계가 다르다.
  final int stageBefore, stageAfter;
  bool get evolved => stageAfter > stageBefore;

  final String day;
  final int attendanceSeeds;
  final int streakSeeds;

  /// 이 도장까지 이어진 연속 출석 일수.
  final int streak;

  bool get milestone => stamped && Rules.streakMilestones.containsKey(streak);
  int get totalSeeds => attendanceSeeds + streakSeeds + perfectSeeds;
}

class AppController extends ChangeNotifier {
  AppController({required this.storage, Clock? clock, this.deviceLang})
      : _realClock = clock ?? DateTime.now;

  final Storage storage;

  /// 기기 언어 코드(앱에서는 main이 넘긴다). 없으면(시험) 한국어.
  final String Function()? deviceLang;
  final Clock _realClock;

  /// 시험용으로 앞뒤로 옮긴 시간(기본 0).
  Duration _skew = Duration.zero;

  /// 앱이 아는 지금 시각. 시험 탭에서 시간을 고르면 그만큼 옮겨진다.
  DateTime clock() => _realClock().add(_skew);
  AppState state = AppState();
  bool loaded = false;
  int _idSeq = 0;

  Future<void> load() async {
    state = await storage.load();
    loaded = true;
    applyLang();
    Analytics.log('app_open', {
      'lang': appLang.name,
      'onboarded': state.onboarded,
      'species': state.species?.name,
      'stage': state.species == null ? null : stage,
      'days': state.petSince == null ? null : clock().difference(DateTime.parse(state.petSince!)).inDays,
      'tasks': state.tasks.length,
    });
    _fillBonusLog();
    _freezeDays();
    final gap = daysSinceLastRecord;
    autoStamped = _stampMissed();
    _seenDay = todayKey;
    _recordDex();
    _greetNewDay(gap);
    _migrate();
    // 저장 공간이 모자라 못 적어도 앱은 열려야 한다(_commit은 실패를 알리기만 한다).
    if (autoStamped.isNotEmpty) {
      await _commit();
    } else {
      notifyListeners();
    }
  }

  /// 예전 저장본을 지금 모양으로 옮긴다. 앱을 켤 때와 예전 백업을 불러왔을 때 모두 거친다(이미 옮긴 것은 그대로).
  void _migrate() {
    // 펫을 맞은 날이 없으면 첫 기록 날로 어림한다.
    if (state.species != null && state.petSince == null) {
      final first = state.sessions.isEmpty ? null : state.sessions.map((s) => s.start).reduce((a, b) => a.isBefore(b) ? a : b);
      state.petSince = dayKey(first ?? clock());
    }
    _hangFirstMotto();
    _makeTrophyWall();
    _widenHouse();
    _remodelHouse();
    _refitTile24();
    _raiseCeiling();
    _turnFourMigrate();
    _hooksMigrate();
    _frontMigrate();
    _fitHouseWindows();
    _mergeGarlands();
    _fillHallStart();
  }

  /// 새 하루에 처음 만났을 때 펫의 인사. [gap]은 마지막 기록 뒤 지난 날 수. 못 한 날은 탓하지 않는다.
  void _greetNewDay(int? gap) {
    if (state.species == null || creditedToday > 0) return;
    if (gap == null) {
      // 할 일만 만들어 두고 아직 한 번도 기록하지 않은 채 며칠 만에 왔을 때.
      final since = state.petSince;
      if (since != null && daysBetween(DateTime.parse(since), DateTime.parse(todayKey)) >= 2) {
        _greeting = tr('왔구나! 우리 5분만 같이 해 볼까?');
      }
    } else if (gap >= Rules.welcomeBackAfterDays) {
      _greeting = tr('왔구나! 오늘 기록하면 씨앗 {p0}개 선물!', {'p0': Rules.welcomeBackSeeds});
    } else if (gap == 2) {
      _greeting = tr('왔구나! 정말 보고 싶었어!');
    } else if (gap == 1) {
      // 어제 기록하고 오늘 처음 열면 어제 한 만큼 알아봐 준다.
      final y = creditedOn(dayKey(addDays(DateTime.parse(todayKey), -1)));
      if (y > 0) _greeting = tr('어제 {p0} 했지! 오늘도 같이 하자!', {'p0': fmtHm(y)});
    }
  }

  /// 지난 날을 굳혀 둔다: 쉰 요일을 적고, 예전 저장본은 지난 날의 목표를 지금 할 일로 어림해 적는다.
  /// 그 뒤로는 할 일을 고치거나 지워도 지난 달성 표시가 바뀌지 않는다.
  void _freezeDays() {
    final today = todayKey;
    final last = state.lastDay;
    if (last != null && state.tasks.isNotEmpty) {
      var d = DateTime.parse(last);
      for (var i = 0; i < 400 && dayKey(d).compareTo(today) < 0; i++) {
        final k = dayKey(d);
        if (tasksOn(k).isEmpty && !state.stamps.contains(k)) state.restDays.add(k);
        d = addDays(d, 1);
      }
    }
    if (last == null) {
      for (final k in {for (final x in state.sessions) if (x.creditedMinutes > 0) x.day}) {
        if (k.compareTo(today) < 0) _noteGoal(k);
      }
    }
    if (last == null || last.compareTo(today) < 0) state.lastDay = today;
  }

  /// 그날의 목표와 목표에 쓴 분을 적어 둔다(기록이 있는 날만).
  void _noteGoal(String day) {
    if (creditedOn(day) <= 0 && !state.checks.containsKey(day)) {
      state.goalLog.remove(day);
      return;
    }
    final checks = _checkOnly(day);
    state.goalLog[day] = [checks ? 0 : goalMinutesOn(day), goalCreditedOn(day), if (checks) _checksLeft(day)];
  }

  /// 저장 파일이 깨져 있었는지. 화면이 한 번 알린 뒤 [clearLoadOutcome]으로 비운다.
  LoadOutcome get loadOutcome => _loadSeen ? LoadOutcome.ok : storage.outcome;
  bool _loadSeen = false;
  void clearLoadOutcome() => _loadSeen = true;

  /// 펫이 한 번만 반겨 줄 말(오랜만에 왔을 때, 기록을 끝내고 왔을 때). 꺼내면 비워진다.
  String? _greeting;
  String? takeGreeting() {
    final g = _greeting;
    _greeting = null;
    return g;
  }

  /// 앱을 열거나 날이 바뀔 때 대신 찍어 준 지난 날 도장(화면에 한 번 알린 뒤 비운다).
  List<StampResult> autoStamped = [];

  /// 켜 둔 기록을 정리하는 동안은 지난 도장 알림을 미룬다(보상 창과 겹치지 않게).
  bool holdMissed = false;

  /// 한 번 본 안내는 다시 띄우지 않는다(owned에 'hint:<이름>'으로 남김).
  bool hintSeen(String name) => state.owned.contains('hint:$name');

  Future<void> markHint(String name) async {
    if (state.owned.add('hint:$name')) await _commit();
  }

  Future<void> _commit() async {
    _notePerfectDay(todayKey);
    _noteGoal(todayKey);
    _recordDex();
    notifyListeners();
    try {
      await storage.save(state);
      saveFailed = false;
    } catch (e, st) {
      // 화면은 이미 바뀌었다. 저장만 못 한 것이니 앱을 멈추지 않고 알린다.
      Analytics.error(e, st, where: 'save');
      if (!saveFailed) {
        saveFailed = true;
        notifyListeners();
      }
    }
  }

  /// 마지막 저장을 못 했다(저장 공간 부족 등). 다음 저장이 되면 풀린다.
  bool saveFailed = false;

  /// 지금 펫의 단계를 도감에 남긴다(내려가지는 않는다).
  void _recordDex() {
    final sp = state.species;
    if (sp == null) return;
    final k = Species.fromName(sp.name).name;
    final cur = state.dex[k];
    if (cur == null || stage > cur) state.dex[k] = stage;
  }

  /// 도감에서 이 종이 도달한 가장 높은 단계. 아직 없으면 null.
  int? dexStage(Species s) => state.dex[s.name];

  // ---------- 시작 ----------
  /// [firstTasks] 는 첫 화면에서 고른 (이름, 분류, 하루 목표 분). 비어 있으면 할 일 없이 시작하고,
  /// 아예 주지 않으면(시험) 기본 두 개를 넣는다.
  Future<void> onboard({
    required String goal,
    required Species species,
    required String petName,
    List<(String, TaskCategory, int)>? firstTasks,
  }) async {
    state
      ..goal = goal.trim()
      ..species = species
      ..petName = petName.trim().isEmpty ? species.defaultPetName : petName.trim()
      ..tutorialDone = false
      ..entered = false
      ..petSince = todayKey
      ..goalSince = todayKey;
    state.petLog
      ..clear()
      ..add({'sp': species.name, 'name': state.petName!, 'from': todayKey});
    _hangFirstMotto();
    final first = firstTasks ??
        (state.tasks.isEmpty ? [(tr('공부하기'), TaskCategory.study, 90), (tr('스트레칭'), TaskCategory.exercise, 20)] : const []);
    state.tasks.insertAll(0, [
      for (final (title, category, minutes) in first)
        TaskItem(id: _newId(), title: title, category: category, targetMinutes: minutes),
    ]);
    Analytics.log('onboarding_done', {'goal_set': state.goal!.isNotEmpty, 'named': petName.trim().isNotEmpty, 'tasks': state.tasks.length, 'lang': appLang.name});
    await _commit();
  }

  /// 시험용: 처음 들어오는 장면을 다시 보게 한다.
  Future<void> debugReplayEntrance() async {
    state.entered = false;
    await _commit();
  }

  /// 처음 들어오는 장면을 다 봤다.
  Future<void> markEntered() async {
    if (state.entered) return;
    state.entered = true;
    await _commit();
  }

  /// 앱을 처음 쓴 날(펫 기록·기록 중 가장 이른 날). 그 전 날은 휴가로 지정할 일이 없다.
  String get firstUseDay {
    var d = todayKey;
    for (final e in state.petLog) {
      final f = e['from'];
      if (f is String && f.compareTo(d) < 0) d = f;
    }
    for (final x in state.sessions) {
      final k = logicalDayKey(x.start);
      if (k.compareTo(d) < 0) d = k;
    }
    return d;
  }

  // ---------- 명예의 전당 ----------
  /// 예전 저장본: 가훈 건 날·펫 기록이 없으면 어림해 채운다.
  void _fillHallStart() {
    if (state.species == null) return;
    String firstDay() {
      if (state.sessions.isEmpty) return todayKey;
      return state.sessions.map((x) => logicalDayKey(x.start)).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    }

    state.goalSince ??= state.petSince ?? firstDay();
    if (state.petLog.isEmpty) {
      state.petLog.add({
        'sp': state.species!.name,
        'name': state.petName ?? state.species!.defaultPetName,
        'from': state.petSince ?? firstDay(),
      });
    }
  }

  /// 지금 함께하는 펫 기록 줄(없으면 null).
  Map<String, String>? get _openPetEntry {
    for (final e in state.petLog.reversed) {
      if (e['to'] == null) return e;
    }
    return null;
  }

  /// [from]~[to](하루 키, 둘 다 포함) 사이에 인정된 기록.
  Iterable<SessionRecord> sessionsBetween(String from, String to) => state.sessions.where((x) {
        final d = x.day;
        return d.compareTo(from) >= 0 && d.compareTo(to) <= 0;
      });

  int minutesBetween(String from, String to) => sessionsBetween(from, to).fold(0, (a, x) => a + x.creditedMinutes);

  /// [from]~[to] 사이에 함께한 펫들(지금 펫은 지금 단계로).
  /// 쉬었다 다시 데려온 펫은 가장 나중 모습으로 한 번만 센다.
  List<PetMark> petsBetween(String from, String to) {
    final out = <Species, PetMark>{};
    for (final e in state.petLog) {
      if ((e['from'] ?? '').compareTo(to) > 0 || (e['to'] != null && e['to']!.compareTo(from) < 0)) continue;
      final sp = Species.fromName(e['sp'] ?? '');
      out[sp] = PetMark(sp, e['name'] ?? '', e['to'] == null ? stage : (int.tryParse(e['stage'] ?? '') ?? 0));
    }
    return out.values.toList();
  }

  /// 펫 한 줄의 함께한 기간 기록 분. 펫을 바꾼 날에는 그 펫과 한 기록만 센다(예전 기록은 누구와 했는지 없어 모두 센다).
  int petEntryMinutes(Map<String, String> e) => sessionsBetween(e['from'] ?? '', e['to'] ?? todayKey)
      .where((x) => x.pet == null || x.pet == e['sp'])
      .fold(0, (a, x) => a + x.creditedMinutes);

  /// 이룬 가훈들(오래된 것부터).
  List<DoneGoal> get doneGoals => [for (var i = 0; i < state.goalsDone.length; i++) DoneGoal.fromMap(i, state.goalsDone[i])];

  /// 목표를 이뤘다: 기간·기록·함께한 펫을 명예의 전당에 남기고, 금색 액자를 집 벽에 건다(새 목표는 [updateGoal]로).
  Future<void> achieveGoal() async {
    final g = state.goal?.trim() ?? '';
    if (g.isEmpty) return;
    Analytics.log('pledge_achieved', {'days': clock().difference(DateTime.parse(state.goalSince ?? state.petSince ?? todayKey)).inDays});
    final today = todayKey;
    final since = state.goalSince ?? state.petSince ?? today;
    // 같은 가훈을 두 번 이루지 않게(새 가훈을 '나중에'로 미룬 경우).
    if (state.goalsDone.isNotEmpty && state.goalsDone.last['goal'] == g && state.goalsDone.last['since'] == since) return;
    final by = <TaskCategory, int>{};
    for (final x in sessionsBetween(since, today)) {
      final cat = recordTask(x.taskId)?.category ?? TaskCategory.life;
      by[cat] = (by[cat] ?? 0) + x.creditedMinutes;
    }
    final top = by.entries.where((e) => e.value > 0).fold<MapEntry<TaskCategory, int>?>(
        null, (a, e) => a == null || e.value > a.value ? e : a);
    final days = state.stamps.where((d) => d.compareTo(since) >= 0 && d.compareTo(today) <= 0).length;
    state.goalsDone.add({
      'goal': g,
      'day': today,
      'since': since,
      'minutes': '${minutesBetween(since, today)}',
      'days': '$days',
      if (top != null) 'top': top.key.name,
      'pets': PetMark.encodeList(petsBetween(since, today)),
      if ((state.notes[today] ?? '').isNotEmpty) 'note': state.notes[today]!,
    });
    await _commit();
  }

  Future<void> updateGoal(String goal) async {
    final g = goal.trim();
    if (g != (state.goal ?? '').trim()) state.goalSince = todayKey;
    state.goal = g;
    await _commit();
  }
  /// 지금 펫 이름 바꾸기.
  Future<void> renamePet(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    // 이모지가 반쪽으로 잘려 깨지지 않게 보이는 글자 수로 자른다.
    state.petName = n.characters.take(Rules.maxPetNameChars).toString();
    _openPetEntry?['name'] = state.petName!;
    await _commit();
  }


  // ---------- 할 일 ----------
  String _newId() => '${clock().microsecondsSinceEpoch}-${_idSeq++}';

  Future<void> addTask(String title, TaskCategory category, int targetMinutes, {int days = TaskItem.everyDay, bool check = false}) async {
    // 예전에 하던 할 일을 같은 이름으로 다시 만들면 그때 쌓은 기록을 이어 간다.
    final old = state.retired.where((r) => r.title == title.trim() && r.category == category && r.check == check).lastOrNull;
    if (old != null) state.retired.remove(old);
    state.tasks.add(TaskItem(
        id: old?.id ?? _newId(),
        title: title.trim(),
        category: category,
        targetMinutes: check ? 0 : targetMinutes,
        days: days == 0 ? TaskItem.everyDay : days,
        check: check));
    await _commit();
  }

  /// [removeTask] 바로 뒤의 되돌리기: 있던 자리에 그대로 돌려놓는다.
  Future<void> restoreTask(TaskItem t, int index) async {
    if (taskById(t.id) != null) return;
    state.retired.removeWhere((r) => r.id == t.id);
    state.tasks.insert(index.clamp(0, state.tasks.length), t);
    await _commit();
  }

  Future<void> updateTask(String id, {String? title, TaskCategory? category, int? targetMinutes, int? days, bool? check}) async {
    final t = taskById(id);
    if (t == null) return;
    if (days != null && days != 0) t.days = days;
    if (title != null && title.trim().isNotEmpty) t.title = title.trim();
    if (category != null) t.category = category;
    if (targetMinutes != null) t.targetMinutes = targetMinutes;
    if (check != null && state.active?.taskId != id) t.check = check;
    if (t.check) t.targetMinutes = 0;
    await _commit();
  }

  /// 할 일 순서 바꾸기(홈 칩·빠른 시작 순서도 이 순서).
  Future<void> moveTask(int from, int to) async {
    if (from < 0 || from >= state.tasks.length) return;
    final t = state.tasks.removeAt(from);
    state.tasks.insert(to.clamp(0, state.tasks.length), t);
    await _commit();
  }

  Future<void> removeTask(String id) async {
    if (state.active?.taskId == id) return;
    final t = taskById(id);
    if (t == null) return;
    state.tasks.remove(t);
    if (state.sessions.any((s) => s.taskId == id) || state.checks.values.any((m) => m.containsKey(id))) state.retired.add(t);
    await _commit();
  }

  /// 그날 하는 할 일(요일로 고름).
  List<TaskItem> tasksOn(String day) {
    final wd = DateTime.parse(day).weekday;
    return state.tasks.where((t) => t.onWeekday(wd)).toList();
  }

  List<TaskItem> get tasksToday => tasksOn(todayKey);

  TaskItem? taskById(String id) {
    for (final t in state.tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// 기록에 보여 줄 할 일: 지운 할 일이어도 이름과 분류를 찾아 준다.
  TaskItem? recordTask(String id) {
    final t = taskById(id);
    if (t != null) return t;
    for (final r in state.retired) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// 기록에 보여 줄 이름. 이름을 남기기 전(12-29 전)에 지운 할 일의 기록은 이름을 알 수 없어 그냥 '기록'이라고만 한다
  /// (1-1 사용자: '지운 할 일'이라는 말은 쓸모가 없다).
  String recordTitle(String id) => recordTask(id)?.title ?? tr('one::기록');

  /// 이름이 [title]인 할 일을 한 날들: (날 → 분, 체크한 날). 지웠다 다시 만든 것도 함께 센다.
  (Map<String, int>, Set<String>) daysOfTask(String title) {
    final ids = {for (final t in [...state.tasks, ...state.retired]) if (t.title == title) t.id};
    final m = <String, int>{};
    for (final s in state.sessions) {
      if (s.creditedMinutes > 0 && ids.contains(s.taskId)) m[s.day] = (m[s.day] ?? 0) + s.creditedMinutes;
    }
    return (m, {for (final e in state.checks.entries) if (e.value.keys.any(ids.contains)) e.key});
  }

  /// 할 일은 있지만 오늘 요일에 하는 것이 없는 날.
  bool get restDayToday => state.tasks.isNotEmpty && tasksToday.isEmpty;

  // ---------- 집계 ----------
  String get todayKey => logicalDayKey(clock());

  String? _seenDay;

  /// 앱을 켜 둔 채 새벽 4시가 지나면 새 하루로 넘긴다(12-20 점검).
  /// 앱을 새로 열 때처럼 마감을 잊은 날의 도장을 찍고 펫이 인사한다(폰에서는 앱이 며칠씩 켜져 있다).
  bool checkDayChange() {
    final k = todayKey;
    final changed = _seenDay != null && _seenDay != k;
    _seenDay = k;
    if (changed) {
      _freezeDays();
      final gap = daysSinceLastRecord;
      autoStamped = [...autoStamped, ..._stampMissed()];
      _greetNewDay(gap);
      unawaited(_commit());
    }
    return changed;
  }

  /// 그날(새벽 4시~다음 날 새벽 4시)에 끝낸 기록. 화면을 그릴 때마다 여러 번 불리고 몇 년 치 기록을 훑으므로,
  /// 기록마다 날짜 글자를 만들지 않고 시각만 견준다.
  Iterable<SessionRecord> sessionsOn(String day) {
    final from = dayStartOf(day), to = addDays(from, 1);
    return state.sessions.where((s) => !s.end.isBefore(from) && s.end.isBefore(to));
  }

  int creditedOn(String day) =>
      sessionsOn(day).fold(0, (a, s) => a + s.creditedMinutes);

  int get creditedToday => creditedOn(todayKey);

  /// 이 할 일을 지금까지 모두 몇 분, 며칠 했는지.
  (int, int) taskTotal(String taskId) {
    var m = 0;
    final days = <String>{};
    for (final s in state.sessions) {
      if (s.taskId != taskId || s.creditedMinutes <= 0) continue;
      m += s.creditedMinutes;
      days.add(s.day);
    }
    return (m, days.length);
  }

  // ---------- 체크만 하는 할 일(12-30 사용자) ----------
  // 보상은 기록한 시간에만 비례하므로(12-24 사용자) 체크 자체로는 씨앗·햇살을 주지 않는다.
  // '모두 달성'에는 체크도 들어가고, 할 일이 체크뿐인 날은 모두 체크하면 출석 도장을 찍을 수 있다.
  /// 오늘 이 할 일을 체크했나.
  bool checkedToday(String taskId) => state.checks[todayKey]?.containsKey(taskId) ?? false;

  /// 오늘 체크했거나 푼다. 체크했으면 true.
  Future<bool> toggleCheck(String taskId) async {
    final t = taskById(taskId);
    if (t == null || !t.check) return false;
    final day = todayKey;
    final m = state.checks.putIfAbsent(day, () => {});
    final on = m.remove(taskId) == null;
    if (on) {
      final now = clock();
      m[taskId] = now.hour * 60 + now.minute;
    }
    if (m.isEmpty) state.checks.remove(day);
    if (on) _greeting = [tr('체크! 잘했어!'), tr('하나 끝! 잊지 않았네!'), tr('좋아, 챙겼다!')][m.length % 3];
    Analytics.log('check', {'cat': t.category.name, 'on': on});
    await _commit();
    return on;
  }

  /// 이 할 일을 체크한 날 수.
  int checkTotal(String taskId) => state.checks.values.where((m) => m.containsKey(taskId)).length;

  /// 그날 체크한 할 일과 시각(자정부터 분), 체크한 순서대로.
  List<(TaskItem?, int)> checksOn(String day) {
    // 새벽 4시 전은 그날의 끝이다.
    int order(int m) => m < 240 ? m + 1440 : m;
    final out = [for (final e in (state.checks[day] ?? const <String, int>{}).entries) (recordTask(e.key), e.value)];
    return out..sort((a, b) => order(a.$2).compareTo(order(b.$2)));
  }

  /// 지금 할 일로 볼 때 그날 할 일이 체크만 하는 것뿐인가.
  bool _checkOnly(String day) {
    final ts = tasksOn(day);
    return ts.isNotEmpty && ts.every((t) => t.check);
  }

  int _checksLeft(String day) => tasksOn(day).where((t) => t.check && !(state.checks[day]?.containsKey(t.id) ?? false)).length;

  /// 오늘 할 일이 체크만 하는 것뿐인가. 홈은 시간 목표 대신 체크 수를 보여 준다.
  bool get checkOnlyToday => _checkOnly(todayKey);

  /// 오늘 체크한 수와 체크할 일 수.
  (int, int) get checkCountToday {
    final n = tasksToday.where((t) => t.check).length;
    return (n - _checksLeft(todayKey), n);
  }

  /// 체크뿐인 날을 모두 체크했나. 지난 날은 그날 적어 둔 것으로 본다(나중에 할 일을 고쳐도 그대로).
  bool _checkDayDone(String day) {
    if (!state.checks.containsKey(day)) return false;
    if (day.compareTo(todayKey) < 0) {
      final g = state.goalLog[day];
      return g != null && g.length > 2 && g[2] == 0;
    }
    return _checkOnly(day) && _checksLeft(day) == 0;
  }

  int taskCreditedToday(String taskId) => taskCreditedOn(todayKey, taskId);

  int taskCreditedOn(String day, String taskId) => sessionsOn(day)
      .where((s) => s.taskId == taskId)
      .fold(0, (a, s) => a + s.creditedMinutes);

  int? get daysSinceLastRecord {
    final days = [for (final s in state.sessions) if (s.creditedMinutes > 0) s.day, ...state.stamps, ...state.checks.keys];
    if (days.isEmpty) return null;
    final last = days.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final today = DateTime.parse(todayKey);
    return daysBetween(DateTime.parse(last), today);
  }

  int get stage => state.species?.stageFor(state.sunshine) ?? 0;

  /// 지금까지 분류별로 인정된 기록 분.
  Map<TaskCategory, int> minutesByCategory() {
    final m = <TaskCategory, int>{};
    for (final s in state.sessions) {
      final c = recordTask(s.taskId)?.category ?? TaskCategory.life;
      m[c] = (m[c] ?? 0) + s.creditedMinutes;
    }
    return m;
  }

  /// 할 일 목표를 다 채울 때 하루에 받는 햇살(기록 + 목표 보너스 + 완벽한 하루 + 출석 도장).
  /// 요일마다 할 일이 다를 수 있어 한 주를 평균한다(12-24: 주말에 보면 기간이 세 배로 보였다).
  int get dailySunshineAtGoal {
    int sunFor(int goal, Iterable<TaskItem> ts) =>
        Rules.sunshineForDay(goal) +
        Rules.bonusSunshineFor(
            ts.fold<int>(0, (a, t) => a + Rules.goalBonusFor(creditedMinutes: t.targetMinutes, targetMinutes: t.targetMinutes)), goal) +
        Rules.perfectDaySunshineFor(goal) +
        Rules.attendanceSunshine;
    var week = 0;
    for (var wd = 1; wd <= 7; wd++) {
      final ts = state.tasks.where((t) => t.onWeekday(wd) && t.targetMinutes > 0);
      if (ts.isNotEmpty) {
        week += sunFor(ts.fold<int>(0, (a, t) => a + t.targetMinutes), ts);
      } else if (state.tasks.any((t) => t.check && t.onWeekday(wd))) {
        week += Rules.attendanceSunshine; // 체크뿐인 날은 도장 햇살만
      }
    }
    // 목표 있는 할 일이 하나도 없으면 하루 60분으로 친다.
    return week == 0 ? sunFor(60, const []) : math.max(1, (week / 7).round());
  }

  /// 이 종을 알에서 어른까지 키우는 데 걸리는 날(매일 목표를 채운다고 칠 때).
  int daysToAdult(Species sp) => (sp.thresholds.last / dailySunshineAtGoal).ceil();

  /// 다음 모습까지 남은 때: 1시간 안쪽이면 분, 아니면 매일 목표를 채울 때의 날수.
  /// 햇살이 기록 시간과 달라져(출석·보너스·오래 하면 덜 쌓임) 시간으로는 맞지 않는다(12-24).
  String timeLeftLabel(int sunshine) => sunshine < 60
      ? Species.timeForSunshine(sunshine)
      : tr('약 {p0}일', {'p0': (sunshine / dailySunshineAtGoal).ceil()});

  /// "약 3주"·"약 4개월" 같은 짧은 말.
  String growTimeLabel(Species sp) {
    final d = daysToAdult(sp);
    if (d < 14) return tr('약 {p0}일', {'p0': d});
    if (d < 60) return tr('약 {p0}주', {'p0': (d / 7).round()});
    return tr('약 {p0}개월', {'p0': (d / 30).round()});
  }

  /// 그날 목표 합계(할 일 목표 분의 합, 목표가 하나도 없으면 60분). 홈 시계의 목표 %가 된다.
  /// 지난 날은 그날 적어 둔 값을 쓴다. 체크만 하는 할 일뿐인 날은 0.
  int goalMinutesOn(String day) {
    if (day.compareTo(todayKey) < 0) {
      if (state.goalLog[day] case final g?) return g[0];
    }
    if (_checkOnly(day)) return 0;
    final sum = tasksOn(day).fold<int>(0, (a, t) => a + t.targetMinutes);
    return sum > 0 ? sum : 60;
  }

  int get todayGoalMinutes => goalMinutesOn(todayKey);

  /// 그날 목표 고리에 쓸 분. 할 일마다 자기 목표까지만 센다(한 가지만 오래 해도 다 차지 않게).
  /// '다 했어요'로 끝낸 할 일은 목표만큼 친다. 목표 있는 할 일이 없으면 모든 기록을 센다.
  int goalCreditedOn(String day) {
    final live = _goalCredited(day);
    if (day.compareTo(todayKey) < 0) {
      if (state.goalLog[day] case final g?) return math.max(g[1], live);
    }
    return live;
  }

  int _goalCredited(String day) {
    final ts = tasksOn(day).where((t) => t.targetMinutes > 0).toList();
    if (ts.isEmpty) return creditedOn(day);
    var m = 0;
    for (final t in ts) {
      if (state.doneEarly.contains('$day|${t.id}')) {
        m += t.targetMinutes;
        continue;
      }
      final done = sessionsOn(day).where((s) => s.taskId == t.id).fold<int>(0, (a, s) => a + s.creditedMinutes);
      m += math.min(done, t.targetMinutes);
    }
    return m;
  }

  /// 그날 목표를 채웠나. 체크뿐인 날은 모두 체크했을 때.
  bool goalMetOn(String day) {
    final goal = goalMinutesOn(day);
    return goal == 0 ? _checkDayDone(day) : goalCreditedOn(day) >= goal;
  }

  /// 오늘 기록을 끝낸 순서대로 (분류, 분). 하루 시계 조각이 된다.
  List<(TaskCategory, int)> todaySegments() => segmentsOn(todayKey);

  /// 그날 기록을 끝낸 순서대로 정렬한 기록.
  List<SessionRecord> sortedSessionsOn(String day) =>
      sessionsOn(day).toList()..sort((a, b) => a.end.compareTo(b.end));

  /// 그날 하루 시계 조각 (분류, 분).
  List<(TaskCategory, int)> segmentsOn(String day) => [
        for (final s in sortedSessionsOn(day))
          if (s.creditedMinutes > 0) (recordTask(s.taskId)?.category ?? TaskCategory.life, s.creditedMinutes),
      ];

  /// 그날 실제로 기록한 시간대 (시작, 끝, 분류). 24시간 하루 시계에 칠한다.
  /// 자정을 넘긴 기록은 그날 안쪽만 남긴다. [withActive]면 지금 기록 중인 것도 넣는다.
  List<(DateTime, DateTime, TaskCategory, bool)> timeBlocksOn(String day, {bool withActive = false}) {
    final d0 = dayStartOf(day);
    final d1 = addDays(d0, 1);
    final out = <(DateTime, DateTime, TaskCategory, bool)>[];
    void add(DateTime a, DateTime b, String taskId, bool running) {
      final s = a.isBefore(d0) ? d0 : a;
      final e = b.isAfter(d1) ? d1 : b;
      if (!e.isAfter(s)) return;
      out.add((s, e, recordTask(taskId)?.category ?? TaskCategory.life, running));
    }
    // 길게 쉰 구간은 빈칸으로 남긴다.
    void addSplit(DateTime from, DateTime to, List<(DateTime, DateTime)> breaks, String taskId, bool running) {
      var at = from;
      for (final (s, e) in breaks) {
        if (e.difference(s).inMinutes < _longBreakMinutes || !s.isAfter(at) || !e.isBefore(to)) continue;
        add(at, s, taskId, running);
        at = e;
      }
      add(at, to, taskId, running);
    }

    for (final r in state.sessions) {
      addSplit(r.start, r.end, r.breaks, r.taskId, false);
    }
    final a = state.active;
    if (withActive && a != null) addSplit(a.start, a.breakStart ?? clock(), a.breaks, a.taskId, true);
    out.sort((x, y) => x.$1.compareTo(y.$1));
    return out;
  }

  /// 이만큼(분) 넘게 쉬면 하루 시계에 빈칸으로 남긴다.
  static const _longBreakMinutes = 5;

  String noteOn(String day) => state.notes[day] ?? '';

  /// 한 줄 일기를 저장한다. 빈 글이면 지운다.
  Future<void> setNote(String day, String text) async {
    final t = text.trim();
    if (t.isEmpty) {
      state.notes.remove(day);
    } else {
      // 입력 칸처럼 눈에 보이는 글자로 센다. 그냥 자르면 이모지가 반으로 쪼개지고 뒷글이 말없이 사라진다.
      state.notes[day] = t.characters.take(100).toString();
    }
    await _commit();
  }

  bool get isVacationToday => state.vacations.contains(todayKey);

  /// 휴가나, 할 일이 없는 요일이라 쉰 날. '못 한 날'로 치지 않는다.
  bool _isDayOff(String day) => state.vacations.contains(day) || state.restDays.contains(day);

  /// 마지막 기록 뒤 지난 날 수에서 휴가일을 뺀 값. 휴가는 '못 한 날'로 치지 않는다.
  int? get daysSinceLastRecordExcludingVacations {
    final gap = daysSinceLastRecord;
    if (gap == null || gap <= 1) return gap;
    final today = DateTime.parse(todayKey);
    var n = gap;
    for (var i = 1; i < gap; i++) {
      if (_isDayOff(dayKey(addDays(today, -i)))) n--;
    }
    return n;
  }

  Mood get mood => computeMood(
        todayMinutes: state.checks.containsKey(todayKey) ? math.max(1, creditedToday) : creditedToday,
        daysSinceLastRecord: daysSinceLastRecordExcludingVacations,
        isVacationToday: isVacationToday,
        gaveFeedbackToday: state.feedbackDays.contains(todayKey),
      );

  int get fullness => fullnessFor(creditedToday);

  /// 오늘까지 이어진 연속 출석 일수. 휴가일은 끊기지 않고 이어 준다.
  int streakEndingOn(DateTime day) {
    var n = 0;
    var d = DateTime(day.year, day.month, day.day);
    while (true) {
      final k = dayKey(d);
      if (state.stamps.contains(k)) {
        n++;
      } else if (!_isDayOff(k)) {
        break;
      }
      d = addDays(d, -1);
      if (n > 3650) break;
    }
    return n;
  }

  /// 오늘 도장을 아직 안 찍었으면 어제까지 이어진 수를 보여 준다(마감 전이라 끊긴 게 아님).
  int get streak {
    final today = DateTime.parse(todayKey);
    if (state.stamps.contains(todayKey) || state.vacations.contains(todayKey)) return streakEndingOn(today);
    return streakEndingOn(addDays(today, -1));
  }

  // ---------- 기록 ----------
  Future<void> start(String taskId) async {
    if (taskById(taskId)?.check ?? false) return; // 시간을 재지 않는 할 일
    if (state.active != null) return;
    state.active = ActiveSession(taskId: taskId, start: clock());
    final t = taskById(taskId);
    Analytics.log('record_start', {'cat': t?.category.name, 'target': t?.targetMinutes, 'done_today': taskCreditedToday(taskId)});
    await _commit();
  }

  Duration get activeElapsed => state.active == null ? Duration.zero : _focusTime(state.active!, clock());

  /// 시작부터 [at]까지 중 쉰 시간을 뺀 실제 집중 시간. [at] 뒤에 쉰 시간은 빼지 않는다.
  Duration _focusTime(ActiveSession a, DateTime at) {
    var paused = Duration(seconds: _unlistedPause(a));
    for (final (s, e) in [...a.breaks, if (a.breakStart != null) (a.breakStart!, at)]) {
      if (!at.isAfter(s)) continue;
      paused += (e.isBefore(at) ? e : at).difference(s);
    }
    final d = at.difference(a.start) - paused;
    return d.isNegative ? Duration.zero : d;
  }

  /// 언제 쉬었는지는 적혀 있지 않은 쉰 시간(초). 예전 저장본에서 이어진 기록에만 있다.
  int _unlistedPause(ActiveSession a) =>
      math.max(0, a.pausedSeconds - a.breaks.fold<int>(0, (n, b) => n + b.$2.difference(b.$1).inSeconds));

  /// 지금 기록에서 집중 시간이 [minutes]분이 된 시각(쉰 시간을 건너뛰어 센다).
  DateTime activeEndAt(int minutes) {
    final a = state.active!;
    var t = a.start.add(Duration(minutes: minutes, seconds: _unlistedPause(a)));
    for (final (s, e) in a.breaks) {
      if (s.isBefore(t)) t = t.add(e.difference(s));
    }
    final last = a.breakStart ?? clock();
    return t.isAfter(last) ? last : t;
  }

  /// 켜 둔 채 잊었을 수 있어 언제까지 했는지 물어볼 때인가: 집중 3시간마다, 또는 3시간 넘게 쉬는 중일 때.
  bool get needsCheckIn {
    final a = state.active;
    if (a == null) return false;
    return activeElapsed.inMinutes >= a.askAfterMinutes || breakElapsed.inMinutes >= Rules.sessionCheckMinutes;
  }

  /// 켜거나 마지막으로 만진(쉬기·이어서·계속 하는 중) 지 한참(12시간) 지난 기록. 계속하고 있었을 리 없다.
  /// 쉬어 가며 하루 종일 쓰는 사람의 기록은 켠 지 12시간이 넘어도 잊은 것이 아니다.
  bool get activeForgotten =>
      state.active != null && clock().difference(state.active!.touched ?? state.active!.start).inHours >= Rules.forgottenAfterHours;

  /// '계속 하는 중': 쉬고 있었으면 이어서 하고, 3시간 뒤에 다시 묻는다.
  Future<void> keepGoing() async {
    final a = state.active;
    if (a == null) return;
    if (a.breakStart != null) _endBreak(a);
    a.touched = clock();
    a.askAfterMinutes = activeElapsed.inMinutes + Rules.sessionCheckMinutes;
    await _commit();
  }

  /// 뽀모도로 켜고 끄기(공부 기록 중).
  Future<void> setPomodoro(bool on) async {
    final a = state.active;
    if (a == null) return;
    a.pomodoro = on;
    if (!on && a.breakStart != null) _endBreak(a);
    if (on) a.pomoDone = activeElapsed.inMinutes ~/ Rules.pomoFocusMinutes;
    await _commit();
  }

  bool get onBreak => state.active?.breakStart != null;

  void _endBreak(ActiveSession a) {
    _closeBreak(a, clock());
  }

  void _closeBreak(ActiveSession a, DateTime at) {
    a.pausedSeconds += at.difference(a.breakStart!).inSeconds;
    a.breaks.add((a.breakStart!, at));
    a.breakStart = null;
  }

  /// 기록 중 잠깐 쉬기(일시정지). 쉬는 시간은 기록에 안 들어간다.
  Future<void> pauseActive() async {
    final a = state.active;
    if (a == null || a.breakStart != null) return;
    a.breakStart = a.touched = clock();
    Analytics.log('break_start', {'min': _focusTime(a, clock()).inMinutes});
    await _commit();
  }

  /// 쉬기를 끝내고 이어서 기록.
  Future<void> resumeActive() async {
    final a = state.active;
    if (a == null || a.breakStart == null) return;
    _endBreak(a);
    a.touched = clock();
    await _commit();
  }

  /// 지금 쉬고 있는 시간.
  Duration get breakElapsed {
    final b = state.active?.breakStart;
    return b == null ? Duration.zero : clock().difference(b);
  }

  /// 쉬는 시간을 건너뛰고 바로 집중으로.
  Future<void> skipBreak() async {
    final a = state.active;
    if (a == null || a.breakStart == null) return;
    _endBreak(a);
    await _commit();
  }

  /// 뽀모도로 단계: 지금 묶음에서 남은 시간. 뽀모도로가 아니면 null.
  Duration? get pomodoroLeft {
    final a = state.active;
    if (a == null || !a.pomodoro) return null;
    if (a.breakStart != null) {
      final left = const Duration(minutes: Rules.pomoBreakMinutes) - clock().difference(a.breakStart!);
      return left.isNegative ? Duration.zero : left;
    }
    final left = Duration(minutes: (a.pomoDone + 1) * Rules.pomoFocusMinutes) - activeElapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// 1초마다 불러 집중 25분이 차면 쉬기로, 쉬기 5분이 지나면 집중으로 바꾼다.
  /// 바뀌었으면 'break' 또는 'focus'.
  Future<String?> pomodoroTick() async {
    final a = state.active;
    if (a == null || !a.pomodoro) return null;
    final now = clock();
    if (a.breakStart == null) {
      if (activeElapsed >= Duration(minutes: (a.pomoDone + 1) * Rules.pomoFocusMinutes)) {
        a.pomoDone++;
        // 정확히 25분 지점에서 쉬기 시작한 것으로 친다(앱을 꺼 두었어도).
        final over = activeElapsed - Duration(minutes: a.pomoDone * Rules.pomoFocusMinutes);
        a.breakStart = now.subtract(over);
        await _commit();
        return 'break';
      }
    } else if (now.difference(a.breakStart!) >= const Duration(minutes: Rules.pomoBreakMinutes)) {
      _closeBreak(a, a.breakStart!.add(const Duration(minutes: Rules.pomoBreakMinutes)));
      await _commit();
      return 'focus';
    }
    return null;
  }

  /// 기록을 끝내고 보상을 준다. [endAt]을 주면 그 시각까지만 인정한다(3시간 확인에 응답이 없을 때).
  Future<StopResult?> stop({DateTime? endAt}) async {
    final a = state.active;
    if (a == null) return null;
    // 쉬는 중에 끝내면 쉬기 시작한 때가 끝난 시각이다.
    var end = endAt ?? clock();
    if (a.breakStart != null && end.isAfter(a.breakStart!)) end = a.breakStart!;
    final rawMinutes = _focusTime(a, end).inMinutes;
    final task = recordTask(a.taskId);
    final today = logicalDayKey(end); // 끝난 날(잊고 있던 기록이면 지난 날)
    final stageBefore = stage;

    final reward = computeSessionReward(
      sessionMinutes: rawMinutes,
      creditedTodayBefore: creditedOn(today),
      taskCreditedBefore: taskCreditedOn(today, a.taskId),
      taskTargetMinutes: task?.targetMinutes ?? 0,
      goalBonusPaid: state.bonusLog['$today|${a.taskId}']?[0] ?? 0,
      doneEarly: state.doneEarly.contains('$today|${a.taskId}'),
    );

    // 출석 도장은 하루 마감 때 찍는다(closeDay). 여기서는 오래 쉬었다 돌아온 첫 기록만 반긴다.
    const attendance = 0, streakBonus = 0;
    var welcome = 0;
    if (reward.creditedMinutes > 0 && today == todayKey && creditedOn(today) == 0) {
      final gap = daysSinceLastRecord;
      if (gap != null && gap >= Rules.welcomeBackAfterDays && !state.bonusLog.containsKey('$today|!')) {
        welcome = Rules.welcomeBackSeeds;
        _logBonus('$today|!', welcome, 0);
      }
    }

    if (reward.creditedMinutes > 0) {
      _greeting = [tr('수고했어! 정말 멋졌어!'), tr('와, 해냈다! 같이 하니까 좋다!'), tr('고생했어! 잠깐 쉬었다 해!')][rawMinutes % 3];
    }
    state.sessions.add(SessionRecord(
      taskId: a.taskId,
      start: a.start,
      end: end,
      creditedMinutes: reward.creditedMinutes,
      seeds: reward.seeds,
      pet: state.species?.name,
      breaks: [
        for (final (s, e) in a.breaks)
          if (e.difference(s).inMinutes >= _longBreakMinutes && e.isBefore(end)) (s, e),
      ],
      restMinutes: ((end.difference(a.start) - _focusTime(a, end)).inSeconds / 60).round(),
    ));
    final stepBefore = state.species?.longStepFor(state.sunshine) ?? 0;
    if (reward.goalBonusSeeds > 0) _addBonusLog('$today|${a.taskId}', reward.goalBonusSeeds, reward.goalBonusSunshine);
    _gainSeeds(reward.seeds + attendance + streakBonus + welcome);
    state.sunshine += reward.sunshine;
    state.active = null;
    _notePerfectDay(today);
    _noteGoal(today);

    final longStep = _passLongSteps(stepBefore);

    TaskCategory? newBranch;
    if (state.branch == null && stage >= Species.branchStage) {
      newBranch = decideBranch(minutesByCategory());
      state.branch = newBranch;
    }
    Analytics.log('record_stop', {
      'cat': task?.category.name,
      'min': rawMinutes,
      'credited': reward.creditedMinutes,
      'seeds': reward.seeds,
      'rest': state.sessions.last.restMinutes,
      'late': endAt != null,
      'goal_hit': (task?.targetMinutes ?? 0) > 0 && taskCreditedOn(today, a.taskId) >= task!.targetMinutes,
    });
    if (stage > stageBefore) Analytics.log('evolve', {'species': state.species?.name, 'stage': stage});
    await _commit();

    return StopResult(
      reward: reward,
      rawMinutes: rawMinutes,
      attendanceSeeds: attendance,
      streakSeeds: streakBonus,
      welcomeBackSeeds: welcome,
      stageBefore: stageBefore,
      stageAfter: stage,
      newBranch: newBranch,
      longStep: longStep,
    );
  }

  /// 깜빡하고 안 켠 기록을 오늘 안에 넣는다(12-20 사용자 점검). 보상은 보통 기록과 같다.
  /// 실패하면 이유 문구를, 성공하면 null과 보상을 돌려준다.
  Future<(StopResult?, String?)> addForgotten(String taskId, DateTime start, DateTime end) => _addRecord(taskId, start, end);

  /// 이 시간으로 오늘 기록을 넣을 수 없는 까닭(넣을 수 있으면 null). [ignore]는 고치는 중인 기록.
  String? recordTimeError(DateTime start, DateTime end, {SessionRecord? ignore}) {
    if (!end.isAfter(start)) return tr('끝난 시각이 시작보다 늦어야 해요.');
    if (end.isAfter(clock().add(const Duration(minutes: 1)))) return tr('아직 오지 않은 시각이에요.');
    // 새벽 4시를 넘겨 이어 한 기록은 끝난 날의 것이라, 고칠 때도 처음 시작한 때까지는 그대로 둘 수 있다.
    final kept = ignore != null && !start.isBefore(ignore.start);
    if ((logicalDayKey(start) != todayKey && !kept) || logicalDayKey(end) != todayKey) return tr('오늘(새벽 4시부터) 기록만 넣을 수 있어요.');
    for (final x in state.sessions) {
      if (!identical(x, ignore) && x.start.isBefore(end) && start.isBefore(x.end)) return tr('그 시간에 이미 다른 기록이 있어요.');
    }
    return null;
  }

  /// [from]은 고치기 전 기록: 쉰 시간을 그대로 옮긴다.
  Future<(StopResult?, String?)> _addRecord(String taskId, DateTime start, DateTime end, {SessionRecord? from}) async {
    if (state.active != null) return (null, tr('기록 중일 때는 넣을 수 없어요.'));
    if (taskById(taskId) == null && (from == null || from.taskId != taskId || recordTask(taskId) == null)) {
      return (null, tr('할 일을 골라 주세요.'));
    }
    if (recordTimeError(start, end, ignore: from) case final err?) return (null, err);
    final a = ActiveSession(taskId: taskId, start: start);
    if (from != null && from.restMinutes > 0 && end.difference(start).inMinutes > from.restMinutes) {
      a.pausedSeconds = from.restMinutes * 60;
      a.breaks.addAll(from.breaks.where((b) => b.$1.isAfter(start) && b.$2.isBefore(end)));
    }
    state.active = a;
    final r = await stop(endAt: end);
    return (r, null);
  }

  // ---------- 보너스(하루 한 번) ----------
  void _logBonus(String key, int seeds, int sun) {
    state.bonusLog[key] = [seeds, sun];
    // 지난 기록은 고칠 수 없으니 며칠 지난 것은 버린다.
    final old = dayKey(addDays(DateTime.parse(todayKey), -7));
    state.bonusLog.removeWhere((k, _) => k.split('|').first.compareTo(old) < 0);
  }

  /// 씨앗을 받는다. 못 돌려받은 몫([AppState.seedDebt])이 있으면 먼저 뺀다.
  void _gainSeeds(int n) {
    final back = math.min(n, state.seedDebt);
    state.seedDebt -= back;
    state.seeds += n - back;
  }

  void _addBonusLog(String key, int seeds, int sun) {
    final had = state.bonusLog[key] ?? const [0, 0];
    _logBonus(key, had[0] + seeds, had[1] + sun);
  }

  /// 지금 기록으로 이 할 일이 그날 받을 수 있는 목표 보너스.
  int _goalBonusOn(String day, String taskId) => Rules.goalBonusFor(
        creditedMinutes: taskCreditedOn(day, taskId),
        targetMinutes: recordTask(taskId)?.targetMinutes ?? 0,
        doneEarly: state.doneEarly.contains('$day|$taskId'),
      );

  /// 그날 할 일을 모두 했으면 마감 때 줄 보너스 [씨앗, 햇살], 아니면 null.
  /// '다 했어요'로 끝낸 할 일도 똑같이 치되, 5분도 기록하지 않고 누르기만 한 할 일이 있으면 없다.
  List<int>? _perfectDayOn(String day) {
    if (!_allTasksDone(day)) return null;
    final ts = tasksOn(day).where((t) => t.targetMinutes > 0);
    if (ts.any((t) => taskCreditedOn(day, t.id) < Rules.minCreditedMinutes)) return null;
    final goal = goalMinutesOn(day);
    return [Rules.perfectDaySeedsFor(goal), Rules.perfectDaySunshineFor(goal)];
  }

  /// 마감 때 줄 보너스를 적어 둔다. 다음 날 할 일을 고쳐도 그날 한 것으로 받게 그날그날 적는다.
  void _notePerfectDay(String day) {
    final p = state.bonusLog.containsKey('$day|*') ? null : _perfectDayOn(day);
    if (p == null) {
      state.perfectReady.remove(day);
    } else {
      state.perfectReady[day] = p;
    }
  }

  /// 오늘 마감하면 받을 '모두 달성' 보너스 (씨앗, 햇살). 없으면 null.
  (int, int)? get perfectReadyToday {
    final p = state.perfectReady[todayKey];
    return p == null ? null : (p[0], p[1]);
  }

  /// 마감 때 햇살을 받는다: 장기 알의 작은 변화와 진화 갈래도 함께 챙긴다.
  void _gainSunshine(int n) {
    final stepBefore = state.species?.longStepFor(state.sunshine) ?? 0;
    state.sunshine += n;
    _passLongSteps(stepBefore);
    if (state.branch == null && stage >= Species.branchStage) state.branch = decideBranch(minutesByCategory());
  }

  /// 적어 둔 '모두 달성' 보너스를 준다(하루 한 번). 준 (씨앗, 햇살).
  (int, int) _payPerfectDay(String day) {
    final p = state.perfectReady.remove(day);
    if (p == null || state.bonusLog.containsKey('$day|*')) return (0, 0);
    _logBonus('$day|*', p[0], p[1]);
    _gainSeeds(p[0]);
    _gainSunshine(p[1]);
    return (p[0], p[1]);
  }

  /// 예전 저장본: 업데이트한 날 이미 받은 보너스를 적어 둔다(그날 또 받지 않게).
  void _fillBonusLog() {
    if (!state.owned.add('bonusLog')) return;
    final day = todayKey;
    // 그때는 목표의 절반(10~30)을 고정으로 더 줬다.
    int flat(TaskItem t) => t.targetMinutes < 20 ? 0 : (t.targetMinutes / 2).round().clamp(10, 30);
    for (final s in sessionsOn(day)) {
      final t = taskById(s.taskId);
      if (t != null && s.seeds > s.creditedMinutes) {
        state.bonusLog['$day|${t.id}'] = [s.seeds - s.creditedMinutes, flat(t)];
      }
    }
    for (final t in state.tasks) {
      if (!state.doneEarly.contains('$day|${t.id}') && !state.doneEarly.contains('$day|${t.id}~')) continue;
      state.bonusLog.putIfAbsent('$day|${t.id}', () => [(taskCreditedOn(day, t.id) * 0.2).round() + flat(t), flat(t)]);
    }
    if (_allTasksDone(day)) {
      final goal = goalMinutesOn(day);
      state.bonusLog['$day|*'] = [Rules.perfectDaySeedsFor(goal), Rules.perfectDaySunshineFor(goal)];
    }
  }

  /// 이 기록을 지우면 함께 돌려놓을 보너스(bonusLog 키 → [씨앗, 햇살]). 남은 기록만으로도 받을 몫은 그대로 둔다.
  Map<String, List<int>> _bonusesLostWithout(SessionRecord s) {
    final day = s.day;
    final task = '$day|${s.taskId}', perfect = '$day|*';
    final perfectBefore = _perfectDayOn(day) != null;
    final i = state.sessions.indexOf(s);
    if (i < 0) return const {};
    state.sessions.removeAt(i);
    final lost = <String, List<int>>{};
    if (state.bonusLog[task] case final paid?) {
      final keep = _goalBonusOn(day, s.taskId);
      final back = paid[0] - keep;
      if (back > 0) lost[task] = [back, (paid[1] * back / paid[0]).round()];
    }
    if (state.bonusLog[perfect] case final paid? when creditedOn(day) == 0 || (perfectBefore && _perfectDayOn(day) == null)) {
      lost[perfect] = paid;
    }
    state.sessions.insert(i, s);
    return lost;
  }

  /// 이 기록을 지우면 돌려놓을 씨앗(보너스 포함).
  int refundSeedsFor(SessionRecord s) => _bonusesLostWithout(s).values.fold(s.creditedMinutes, (a, b) => a + b[0]);

  /// 오늘 기록 하나를 지운다. 받은 씨앗(목표 보너스 포함)은 돌려놓고, 햇살은 지금 단계 아래로는 내리지 않는다.
  /// 씨앗을 이미 써서 모자라면 다음에 받을 때 뺀다.
  /// 이 기록으로 받은 '오늘 할 일 다 함' 보너스도 함께 돌려놓는다(지우고 다시 넣어 보너스를 또 받지 않게).
  Future<bool> deleteSession(SessionRecord s, {bool save = true}) async {
    final day = s.day;
    if (day != todayKey) return false;
    if (!state.sessions.contains(s)) return false;
    final dayMinutes = creditedOn(day);
    var seeds = s.creditedMinutes;
    var sun = Rules.sunshineForDay(dayMinutes) - Rules.sunshineForDay(dayMinutes - s.creditedMinutes);
    for (final MapEntry(key: k, value: b) in _bonusesLostWithout(s).entries) {
      final paid = state.bonusLog.remove(k)!;
      if (paid[0] > b[0] || paid[1] > b[1]) state.bonusLog[k] = [paid[0] - b[0], paid[1] - b[1]];
      seeds += b[0];
      sun += b[1];
    }
    state.sessions.remove(s);
    state.seedDebt += math.max(0, seeds - state.seeds);
    state.seeds = math.max(0, state.seeds - seeds);
    // 햇살은 그 기록을 함께한 펫에게서 뺀다(그 뒤 펫을 바꿨을 수 있다).
    final parked = s.pet == state.species?.name ? null : state.parked[s.pet];
    final sp = parked == null ? state.species : Species.fromName(s.pet!);
    if (sp != null) {
      final cur = parked == null ? state.sunshine : (parked['sun'] as int?) ?? 0;
      final next = math.max(sp.floorFor(cur), cur - sun);
      if (parked == null) {
        state.sunshine = next;
      } else {
        parked['sun'] = next;
      }
    }
    if (save) {
      Analytics.log('record_delete', {'min': s.creditedMinutes});
      await _commit();
    }
    return true;
  }

  /// 오늘 기록 하나를 고친다(할 일·시작·끝). 보상은 지웠다 다시 넣은 것처럼 다시 셈한다. 실패하면 그대로 둔다.
  Future<(StopResult?, String?)> editSession(SessionRecord old, String taskId, DateTime start, DateTime end) async {
    if (old.day != todayKey) return (null, tr('오늘 기록만 고칠 수 있어요.'));
    final idx = state.sessions.indexOf(old);
    if (idx < 0) return (null, tr('기록을 찾지 못했어요.'));
    final seeds0 = state.seeds, sun0 = state.sunshine, debt0 = state.seedDebt;
    final bonus0 = Map.of(state.bonusLog);
    final parked0 = {for (final e in state.parked.entries) e.key: Map.of(e.value)};
    await deleteSession(old, save: false);
    final (r, err) = await _addRecord(taskId, start, end, from: old);
    // 이미 마감하고 받은 보너스는 고친 뒤에도 자격이 되면 바로 다시 넣는다.
    if (err == null && bonus0.containsKey('$todayKey|*')) _payPerfectDay(todayKey);
    Analytics.log('record_edit', {'ok': err == null, 'min_before': old.creditedMinutes, 'min_after': r?.reward.creditedMinutes});
    if (err != null) {
      state.sessions.insert(idx, old);
      state.seeds = seeds0;
      state.sunshine = sun0;
      state.seedDebt = debt0;
      state.bonusLog
        ..clear()
        ..addAll(bonus0);
      state.parked
        ..clear()
        ..addAll(parked0);
      await _commit();
    }
    if (err == null) await _commit();
    return (r, err);
  }

  /// 오늘 목표를 아직 못 채운 할 일 수.
  int get tasksLeftToday {
    var n = 0;
    for (final t in tasksToday) {
      if ((t.check || t.targetMinutes > 0) && !taskDoneToday(t.id)) n++;
    }
    return n;
  }

  /// 오늘 이 할 일을 끝냈나: 목표 시간을 채웠거나 '다 했어요'를 눌렀거나.
  bool taskDoneToday(String taskId) {
    final t = taskById(taskId);
    if (t == null) return false;
    if (t.check) return checkedToday(taskId);
    return taskCreditedToday(taskId) >= t.targetMinutes || state.doneEarly.contains('$todayKey|$taskId');
  }

  /// '다 했어요'로 끝낸 할 일인가(목표 시간은 못 채웠지만).
  bool taskDoneEarly(String taskId) => state.doneEarly.contains('$todayKey|$taskId');

  /// 하루 목표 고리에 쓸 분(할 일마다 목표까지만).
  int get goalCreditedToday => goalCreditedOn(todayKey);

  /// 목표보다 일찍 끝났을 때 오늘 이 할 일을 달성으로 친다. 기록 중이면 먼저 끝낸다.
  /// 목표 보너스는 5분 이상 기록했으면 달성과 똑같이 준다(12-24 사용자). 이어서 더 하면 늘어난 만큼 마저 준다.
  Future<EarlyDoneResult?> markDoneEarly(String taskId) async {
    final t = taskById(taskId);
    if (t == null || t.targetMinutes <= 0) return null;
    StopResult? stopped;
    if (state.active?.taskId == taskId) stopped = await stop();
    if (taskDoneToday(taskId)) return EarlyDoneResult(stopped: stopped);
    Analytics.log('done_early', {'cat': t.category.name, 'done': taskCreditedToday(taskId), 'target': t.targetMinutes});
    final today = todayKey;
    state.doneEarly.add('$today|$taskId');
    final stepBefore = state.species?.longStepFor(state.sunshine) ?? 0;
    final key = '$today|$taskId';
    final bonus = math.max(0, _goalBonusOn(today, taskId) - (state.bonusLog[key]?[0] ?? 0));
    var sun = 0;
    if (bonus > 0) {
      sun = Rules.bonusSunshineFor(bonus, creditedToday);
      _addBonusLog(key, bonus, sun);
      _gainSeeds(bonus);
      state.sunshine += sun;
    }
    _passLongSteps(stepBefore);
    await _commit();
    return EarlyDoneResult(stopped: stopped, bonusSeeds: bonus, bonusSunshine: sun);
  }

  /// '다 했어요'를 되돌린다(이미 받은 보너스는 그대로, 다시 눌러도 또 주지 않는다).
  Future<void> undoDoneEarly(String taskId) async {
    if (state.doneEarly.remove('$todayKey|$taskId')) await _commit();
  }

  /// 그날 목표가 있는 할 일을 모두 채웠는가('다 했어요' 포함). 체크만 하는 할 일도 남아 있으면 아직이다.
  bool _allTasksDone(String day) {
    final ts = tasksOn(day).where((t) => t.targetMinutes > 0).toList();
    if (ts.isEmpty || _checksLeft(day) > 0) return false;
    for (final t in ts) {
      if (state.doneEarly.contains('$day|${t.id}')) continue;
      final m = sessionsOn(day).where((s) => s.taskId == t.id).fold<int>(0, (a, s) => a + s.creditedMinutes);
      if (m < t.targetMinutes) return false;
    }
    return true;
  }

  Future<void> cancelActive() async {
    if (state.active case final a?) Analytics.log('record_cancel', {'min': _focusTime(a, clock()).inMinutes});
    state.active = null;
    await _commit();
  }

  // ---------- 하루 마감·출석 도장 ----------
  /// 오늘 도장을 찍을 수 있는가: 5분 이상 기록했거나, 체크뿐인 날을 모두 체크했고, 아직 안 찍었다.
  bool get canStampToday => (creditedToday > 0 || _checkDayDone(todayKey)) && !state.stamps.contains(todayKey);

  /// [day]를 마감한다: 도장(아직이면)과 '모두 달성' 보너스를 준다.
  StampResult _close(String day) {
    final before = stage;
    final grown = grownUp;
    final stamp = !state.stamps.contains(day);
    if (stamp) state.stamps.add(day);
    final streak = streakEndingOn(DateTime.parse(day));
    final attendance = stamp ? Rules.attendanceSeeds : 0, bonus = stamp ? Rules.streakBonusFor(streak) : 0;
    final sun = stamp ? Rules.attendanceSunshine : 0;
    _gainSeeds(attendance + bonus);
    if (sun > 0) _gainSunshine(sun);
    final (perfSeeds, perfSun) = _payPerfectDay(day);
    return StampResult(
      day: day,
      stamped: stamp,
      attendanceSeeds: attendance,
      streakSeeds: bonus,
      streak: streak,
      perfectSeeds: perfSeeds,
      perfectSunshine: perfSun,
      totalSunshine: grown ? 0 : sun + perfSun,
      stageBefore: before,
      stageAfter: stage,
    );
  }

  /// 하루 마감: 한 줄 일기를 남기고(비워도 됨) 출석 도장을 찍고, 할 일을 모두 했으면 보너스를 준다.
  /// 일찍 마감한 뒤 할 일을 마저 했으면 다시 마감할 때 보너스만 준다. 줄 것이 없으면 null.
  Future<StampResult?> closeDay({String? note}) async {
    if (note != null) state.notes[todayKey] = note.trim();
    if (note != null && note.trim().isEmpty) state.notes.remove(todayKey);
    StampResult? r;
    if (canStampToday || perfectReadyToday != null) r = _close(todayKey);
    Analytics.log('day_close', {
      'stamped': r?.stamped ?? false,
      'streak': r?.streak,
      'note': (note ?? '').trim().isNotEmpty,
      'goal_met': goalMetOn(todayKey),
      'perfect': r?.perfectSeeds ?? 0,
      'min': creditedToday,
      'hour': clock().hour,
    });
    if (r != null && r.evolved) Analytics.log('evolve', {'species': state.species?.name, 'stage': stage});
    await _commit();
    return r;
  }

  /// 잊고 있던 기록을 지난 날에 넣은 뒤: 그날 도장을 찍고 화면에 알린다.
  Future<void> settleMissedDays() async {
    autoStamped = [...autoStamped, ..._stampMissed()];
    if (autoStamped.isNotEmpty) await _commit();
  }

  /// 마감을 잊은 지난 날의 도장과 '모두 달성' 보너스를 대신 챙겨 준다. 연속 출석이 끊기지 않게.
  List<StampResult> _stampMissed() {
    final today = todayKey;
    final days = {
      for (final s in state.sessions)
        if (s.creditedMinutes > 0 && !state.stamps.contains(s.day)) s.day,
      for (final d in state.checks.keys)
        if (!state.stamps.contains(d) && _checkDayDone(d)) d,
      ...state.perfectReady.keys,
    }.where((d) => d.compareTo(today) < 0).toList()
      ..sort();
    return [for (final d in days) _close(d)];
  }

  Future<void> setReminder({bool? on, int? minutes}) async {
    if (on != null) state.reminderOn = on;
    if (minutes != null) state.reminderMinutes = minutes;
    await _commit();
  }

  /// 앱 전체를 한 파일(JSON)로. 휴대폰을 바꾸거나 앱을 다시 깔 때 되살리는 용도.
  String exportBackup() {
    final now = clock();
    return const JsonEncoder.withIndent(' ').convert({
      'app': 'haru_sprout',
      'kind': 'backup',
      'v': 1,
      'at': now.toIso8601String(),
      'state': jsonDecode(state.toJsonString()),
    });
  }

  String get backupFileName => 'haru-sprout-backup-$todayKey.json';

  /// 백업 파일을 읽어 미리 보기용 요약을 준다. 하루새싹 백업이 아니면 null.
  BackupInfo? readBackup(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map<String, dynamic> || j['app'] != 'haru_sprout' || j['state'] is! Map) return null;
      final st = AppState.fromJsonString(jsonEncode(j['state']));
      if (!st.onboarded) return null;
      final minutes = st.sessions.fold<int>(0, (a, s) => a + s.creditedMinutes);
      return BackupInfo(
        at: DateTime.tryParse('${j['at']}'),
        pet: st.species == null
            ? null
            : '${st.petName ?? st.species!.label} (${st.species!.names[st.species!.stageFor(st.sunshine).clamp(0, st.species!.names.length - 1)]})',
        days: st.stamps.length,
        minutes: minutes,
        seeds: st.seeds,
        state: st,
      );
    } catch (e) {
      debugPrint(tr('백업 읽기 실패: {p0}', {'p0': e}));
      return null;
    }
  }

  /// 백업으로 지금 상태를 통째로 바꾼다. 백업에 든 진행 중 기록은 버린다(시간이 엉키지 않게).
  /// 바꾸기 전 상태는 [undoRestore]로 되돌릴 수 있게 앱을 끌 때까지 들고 있는다.
  Future<void> restoreBackup(BackupInfo b) async {
    final st = b.state;
    st.active = null;
    // 시험판에서 만든 백업이 정식 앱에 시험용 탭을 열지 않게.
    st.testMode = state.testMode;
    // 친구 연결은 이 휴대폰의 계정 일이라 백업을 따르지 않는다. 쓰던 연결이 화면에서만 꺼진 채 남지 않게.
    if (friendsOn) {
      st.owned.add('hint:friendsOn');
    } else {
      st.owned.remove('hint:friendsOn');
    }
    Analytics.log('backup_restore');
    _beforeRestore = state.toJsonString();
    state = st;
    applyLang();
    _migrate();
    _fillBonusLog();
    _freezeDays();
    autoStamped = _stampMissed();
    _greeting = null;
    await _commit();
  }

  String? _beforeRestore;

  /// 방금 한 백업 불러오기를 되돌린다. 되돌릴 것이 없으면 false.
  Future<bool> undoRestore() async {
    final s = _beforeRestore;
    if (s == null) return false;
    _beforeRestore = null;
    state = AppState.fromJsonString(s);
    autoStamped = []; // 방금 불러온 백업의 도장 알림이 남지 않게
    applyLang();
    await _commit();
    return true;
  }

  /// 기록을 표 형식(CSV)으로. 엑셀·스프레드시트에서 바로 열린다.
  String exportCsv() {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final b = StringBuffer(tr('\uFEFF날짜,시작,끝,할 일,분류,인정 분,씨앗\n'));
    final sorted = [...state.sessions]..sort((a, b) => a.start.compareTo(b.start));
    String hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    for (final s in sorted) {
      final t = recordTask(s.taskId);
      b.writeln([
        s.day, hm(s.start), hm(s.end), q(t?.title ?? ''),
        t?.category.label ?? '', s.creditedMinutes, s.seeds,
      ].join(','));
    }
    if (state.checks.isNotEmpty) {
      b.writeln();
      b.writeln(tr('날짜,시각,체크한 할 일'));
      for (final d in (state.checks.keys.toList()..sort())) {
        for (final (t, m) in checksOn(d)) {
          b.writeln('$d,${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')},${q(t?.title ?? '')}');
        }
      }
    }
    if (state.notes.isNotEmpty) {
      b.writeln();
      b.writeln(tr('날짜,한 줄 일기'));
      for (final k in (state.notes.keys.toList()..sort())) {
        b.writeln('$k,${q(state.notes[k]!)}');
      }
    }
    return b.toString();
  }

  Future<void> setSound(bool on) async {
    state.soundOn = on;
    await _commit();
  }

  Future<void> setTutorialDone(bool done) async {
    if (done != state.tutorialDone) Analytics.log(done ? 'tutorial_done' : 'tutorial_replay');
    state.tutorialDone = done;
    await _commit();
  }

  Future<void> setHouseCam(String mode) async {
    state.houseCam = mode;
    await _commit();
  }

  Future<void> setMusic({bool? on, bool? focus, String? sound}) async {
    if (on != null) state.musicOn = on;
    if (focus != null) state.focusMusicOn = focus;
    if (sound != null) state.focusSound = sound;
    await _commit();
  }

  /// 펫이 자는 시간(밤 11시~아침 6시, 휴가일).
  /// 시험용: 하늘 시각을 고정(null이면 실제 시각). 저장하지 않는다.
  int? skyHourOverride;

  /// 앱 전체 시각을 오늘(새벽 4시 기준 하루) 안의 h시로 옮긴다. 잠·음악·하늘·말이 모두 따라간다.
  void setSkyHour(int? h) {
    skyHourOverride = h;
    if (h == null) {
      _skew = Duration.zero;
    } else {
      final real = _realClock();
      final r4 = real.subtract(const Duration(hours: 4));
      final dayStart = DateTime(r4.year, r4.month, r4.day, 4);
      final target = dayStart.add(Duration(hours: (h - 4) % 24, minutes: real.minute, seconds: real.second));
      _skew = target.difference(real);
    }
    notifyListeners();
  }

  /// 집 하늘·불빛에 쓰는 시각(= 앱 시각).
  DateTime skyNow() => clock();

  bool get petSleepingNow {
    final h = skyNow().hour;
    final bedtime = isVacationToday || h >= 23 || h < 6;
    if (!bedtime) return false;
    // 자는 펫을 누르면 30분 동안 깨어 있다(12-22 사용자: 밤에 설치하면 바로 자고, 무조건 자는 건 별로).
    final w = _wokeUntil;
    return w == null || !skyNow().isBefore(w);
  }

  DateTime? _wokeUntil;
  Timer? _sleepAgain;

  /// 자는 펫을 깨운다. 30분 뒤 다시 잔다(앱을 다시 켜도 그 시간 안이면 깨어 있음은 이 실행 동안만).
  void wakePet() {
    if (!petSleepingNow) return;
    _wokeUntil = skyNow().add(petWakeSpan);
    _sleepAgain?.cancel();
    _sleepAgain = Timer(petWakeSpan + const Duration(seconds: 1), notifyListeners);
    notifyListeners();
  }

  static const petWakeSpan = Duration(minutes: 30);

  // ---------- 휴가 ----------
  Future<void> giveFeedbackToday() async {
    state.feedbackDays.add(todayKey);
    await _commit();
  }

  // ---------- 상점·방 꾸미기 ----------
  bool owns(String itemId) => state.owned.contains(itemId);

  /// 이 가구를 몇 개 가졌나(여러 개 살 수 있는 가구는 'id', 'id#2' … 로 가짐).
  int furnitureCount(String id) => [for (var n = 0; n < furnitureMaxCopies; n++) furnitureKey(id, n == 0 ? 0 : n + 1)].where(owns).length;

  /// 가진 것 중 집에 놓이지 않은 첫 개의 이름. 다 놓였으면 null.
  String? spareFurnitureKey(String id) {
    for (var n = 0; n < furnitureMaxCopies; n++) {
      final k = furnitureKey(id, n == 0 ? 0 : n + 1);
      if (owns(k) && placementOf(k) == null) return k;
    }
    return null;
  }

  /// 같은 가구를 하나 더 산다(여러 개 살 수 있는 가구만). 새로 생긴 이름을 돌려준다.
  Future<String?> buyAnother(String id) async {
    final f = furnitureById(id);
    final price = f == null ? 0 : furnitureCopyPrice(f);
    if (f == null || !furnitureMulti(id) || !owns(id) || state.seeds < price) return null;
    for (var n = 2; n <= furnitureMaxCopies; n++) {
      final k = furnitureKey(id, n);
      if (owns(k)) continue;
      state.seeds -= price;
      state.owned.add(k);
      Analytics.log('purchase', {'kind': 'furniture', 'id': id, 'price': price, 'copy': n});
      await _commit();
      return k;
    }
    return null;
  }

  /// 씨앗으로 가구를 산다. 이미 있거나 씨앗이 모자라면 false.
  Future<bool> buy(String itemId) async {
    final f = furnitureById(itemId);
    if (f == null || owns(itemId) || state.seeds < f.price) return false;
    state.seeds -= f.price;
    state.owned.add(itemId);
    Analytics.log('purchase', {'kind': 'furniture', 'id': itemId, 'price': f.price});
    await _commit();
    return true;
  }

  // ---------- 벽 장식 ----------
  /// 가훈은 처음 한 번 거실 벽 액자에 걸어 둔다(예전 저장본도). 뗀 뒤엔 다시 걸지 않는다.
  void _hangFirstMotto() {
    if (state.owned.contains('mottoInit')) return;
    state.owned.add('mottoInit');
    if (state.wall.values.any((v) => wallItemById(v)?.motto ?? false)) return;
    final free = [
      defaultMottoSlot,
      for (final s in houseWallSlots)
        if (s.room == startRoomId) s.id,
    ].where((id) => !state.wall.containsKey(id));
    if (free.isNotEmpty) state.wall[free.first] = freeMottoId;
    // 가훈 액자에 가리는 기본 창문은 뗀다(가진 개수는 그대로).
    for (final e in state.wall.entries.toList()) {
      if (e.value != houseWindowId) continue;
      final rest = Map.of(state.wall)..remove(e.key);
      if (!houseCanHang(rest, state.rooms, houseWindowId, e.key)) state.wall.remove(e.key);
    }
  }

  /// 예전 저장본: 가훈 액자를 새 자리로 옮기고, 기본 자리의 화분을 비켜 트로피 자리를 만든다(한 번만).
  void _makeTrophyWall() {
    // 이룬 가훈은 집에 걸지 않는다(사용자 12-17). 예전에 걸린 것은 내린다.
    state.wall.removeWhere((_, v) => doneIndexOf(v) != null);
    if (state.owned.contains('trophyInit')) return;
    state.owned.add('trophyInit');
    if (state.wall['h6-18'] == freeMottoId && !state.wall.containsKey(mottoSlotId)) {
      state.wall.remove('h6-18');
      state.wall[mottoSlotId] = freeMottoId;
    }
    final plant = state.house.where((p) => p.itemId == 'plant' && p.x == 15 && p.y == 17).firstOrNull;
    if (plant != null) {
      final busy = {for (final p in state.house) if (p != plant) ...p.tiles};
      if (!busy.contains((23, 22)) && !busy.contains((24, 22))) {
        plant
          ..x = 23
          ..y = 22;
      }
    }
  }

  /// 거실·공부방을 12칸에서 16칸으로 넓힌 집(12-18)으로 예전 저장본을 옮긴다: 가구는 가로로 밀고,
  /// 창문 자리에 걸린 것은 새 창문 자리로, 나머지 벽 장식은 밀린 칸으로(못 걸면 내림).
  void _widenHouse() {
    if (!state.owned.remove('widenOld')) return;
    for (final p in state.house) {
      p.x += houseWidenShift(p.x);
    }
    const oldWinCols = {6: [16, 21], 1: [16, 21], 4: [30], 0: [30], 2: [7], 5: [7]};
    final slotRe = RegExp(r'^h(\d+)-(\d+)$');
    String? moved(String slot) {
      final m = slotRe.firstMatch(slot);
      if (m == null) return slot == mottoSlotId ? slot : null;
      final rid = int.parse(m.group(1)!), k = int.parse(m.group(2)!);
      if (!houseRooms.any((r) => r.id == rid)) return null;
      final idx = oldWinCols[rid]?.indexOf(k) ?? -1;
      final newWins = houseWindowCols(houseRoomById(rid));
      final nk = idx >= 0 && idx < newWins.length ? newWins[idx] : k + houseWidenShift(k);
      return 'h$rid-$nk';
    }

    final old = Map.of(state.wall);
    state.wall.clear();
    for (final e in old.entries) {
      final slot = moved(e.key);
      if (slot == null || houseWallSlotById(slot) == null) continue;
      if (houseCanHang(state.wall, state.rooms, e.value, slot)) state.wall[slot] = e.value;
    }
    for (final k in state.owned.where((k) => k.startsWith('winGiven:')).toList()) {
      state.owned.remove(k);
      final slot = moved(k.substring('winGiven:'.length));
      if (slot != null) state.owned.add('winGiven:$slot');
    }
  }

  /// 예전 집(여러 방을 골라 열던 집)을 리모델링 집으로 옮긴다(한 번만).
  /// 열었던 방 수만큼 정해진 순서로 방을 붙이고, 넘치는 방 값은 돌려준다. 새 자리에 못 놓이는 가구는 넣어 둔다.
  void _remodelHouse() {
    if (state.owned.contains('remodelInit')) return;
    state.owned.add('remodelInit');
    const oldPrice = {4: 1000, 2: 2000, 1: 1500, 5: 2500, 0: 1200, 3: 1800, 7: 800};
    final had = state.rooms.where((id) => id != startRoomId).toList()..sort((a, b) => oldPrice[a]!.compareTo(oldPrice[b]!));
    final built = houseBuildOrder.where((id) => !houseRoomById(id).soon).toList();
    final n = math.min(had.length, built.length);
    for (final id in had.skip(n)) {
      state.seeds += oldPrice[id] ?? 0;
    }
    state.rooms
      ..clear()
      ..add(startRoomId)
      ..addAll(built.take(n));
    state.roomThemes.removeWhere((id, _) => !state.rooms.contains(id));
    state.roomFloors.removeWhere((id, _) => !state.rooms.contains(id));
    state.wall.removeWhere((slot, _) => houseWallSlotById(slot) == null || !state.rooms.contains(houseWallSlotById(slot)!.room));
    final kept = <HousePlacement>[];
    for (final p in state.house) {
      if (HouseMap(state.rooms, kept).canPlace(p)) kept.add(p);
    }
    state.house
      ..clear()
      ..addAll(kept);
  }

  /// 칸을 32px에서 24px로 줄이며(12-18) 가구가 차지하는 칸이 늘었다. 예전 배치에서 겹치는 가구는
  /// 가까운 빈자리로 옮기고, 자리가 없으면 넣어 둔다. 벽 장식도 다시 맞춰 보고 안 들어가면 내린다.
  /// 방을 지어 새로 생긴 문 앞을 막는 가구는 가까운 빈자리로 옮긴다(자리가 없으면 넣어 둔다).
  void _clearNewDoors() => _relocateBlocked();

  void _refitTile24() {
    if (state.owned.contains('tile24')) return;
    state.owned.add('tile24');
    _relocateBlocked();
    final old = Map.of(state.wall);
    state.wall.clear();
    for (final e in old.entries) {
      if (houseCanHang(state.wall, state.rooms, e.value, e.key)) state.wall[e.key] = e.value;
    }
  }

  /// 12-19 벽을 3 → 4칸으로 높였다. 아래층 방 바닥 줄은 그대로지만 공부방은 맨 아래 한 줄(12)이 벽이 됐다.
  /// 그 줄 가구는 한 칸 위로 올려 보고, 안 맞으면 가까운 빈자리로 옮긴다. 벽 장식도 다시 맞춰 본다.
  /// 12-20 앞·옆·뒤 그림이 생긴 가구: 예전 '뒤집기'(rot 1)는 이제 옆모습 거울(rot 3).
  void _turnFourMigrate() {
    if (state.owned.contains('turn4b')) return;
    state.owned.add('turn4b');
    for (var i = 0; i < state.house.length; i++) {
      final p = state.house[i];
      if (houseTurnFourSince1220.contains(p.itemId) && p.rot == 1) state.house[i] = p.copyWith(rot: houseFrontBackOnly(p.itemId) ? 0 : 3);
    }
    _relocateBlocked();
  }

  /// 12-27 가구 각도 맞추기: 비스듬히 놓여 있던 냉장고·오븐·옷장·괘종시계를 한 번만 정면으로 돌린다.
  /// 바구니 침대는 세로 방향이 없어져 차지하는 칸이 바뀌니 자리도 다시 맞춘다.
  void _frontMigrate() {
    if (state.owned.contains('front1227')) return;
    state.owned.add('front1227');
    for (final p in state.house) {
      if (p.turn == HouseTurn.tilt) p.rot = houseDefaultRot(p.itemId);
    }
    _relocateBlocked();
  }

  /// 12-20 벽 장식 자리를 같은 간격 고리로 바꿨다: 걸린 장식은 같은 방의 가장 가까운 고리로, 줄 장식은 줄 자리로.
  void _hooksMigrate() {
    if (state.owned.contains('hooks1220')) return;
    state.owned.add('hooks1220');
    final re = RegExp(r'^h(\d+)-(\d+)$');
    double? oldCx(String slot) {
      final m = re.firstMatch(slot);
      return m == null ? null : (int.parse(m.group(2)!) + 0.5) * houseTile;
    }

    String? nearest(int room, double cx, String id, Map<String, String> wall) {
      String? best;
      var bd = double.infinity;
      for (final s in houseWallSlots) {
        if (s.room != room || s.id == mottoSlotId || !houseCanHang(wall, state.rooms, id, s.id)) continue;
        final d = (s.cx - cx).abs();
        if (d < bd) {
          bd = d;
          best = s.id;
        }
      }
      return best;
    }

    final old = state.wall.entries.toList()..sort((a, b) => (oldCx(a.key) ?? 0).compareTo(oldCx(b.key) ?? 0));
    state.wall.clear();
    final moved = <String, String>{};
    for (final e in old) {
      if (e.key == mottoSlotId || (houseWallSlotById(e.key)?.garland ?? false)) {
        state.wall[e.key] = e.value;
        continue;
      }
      final m = re.firstMatch(e.key);
      final cx = oldCx(e.key);
      if (m == null || cx == null) continue;
      final to = nearest(int.parse(m.group(1)!), cx, e.value, state.wall);
      if (to == null) continue;
      state.wall[to] = e.value;
      moved[e.key] = to;
    }
    for (final k in state.owned.where((k) => k.startsWith('winGiven:')).toList()) {
      final slot = k.substring('winGiven:'.length);
      if (houseWallSlotById(slot) != null && !moved.containsKey(slot)) continue;
      state.owned.remove(k);
      final m = re.firstMatch(slot);
      final cx = oldCx(slot);
      if (moved[slot] case final to?) {
        state.owned.add('winGiven:$to');
      } else if (m != null && cx != null) {
        final to = nearest(int.parse(m.group(1)!), cx, houseWindowId, {});
        if (to != null) state.owned.add('winGiven:$to');
      }
    }
  }

  void _raiseCeiling() {
    if (state.owned.contains('wall4')) return;
    state.owned.add('wall4');
    final study = houseRoomById(1);
    for (var i = 0; i < state.house.length; i++) {
      final p = state.house[i];
      if (p.y == study.floorBottom + 1 && p.x >= study.left && p.x <= study.right) state.house[i] = p.copyWith(y: study.floorBottom);
    }
    _relocateBlocked();
    final old = Map.of(state.wall);
    state.wall.clear();
    for (final e in old.entries) {
      if (houseCanHang(state.wall, state.rooms, e.value, e.key)) state.wall[e.key] = e.value;
    }
  }

  /// 지금 규칙으로 놓을 수 없는 가구를 가까운 빈자리로 옮긴다(놓은 순서는 그대로).
  void _relocateBlocked() {
    final kept = <HousePlacement>[];
    // 큰 가구부터 자리를 잡는다(러그는 다른 가구와 겹쳐도 되니 마지막).
    final order = [...state.house]..sort((a, b) {
        if (a.item.flat != b.item.flat) return a.item.flat ? 1 : -1;
        return (b.w * b.h).compareTo(a.w * a.h);
      });
    for (final p in order) {
      final map = HouseMap(state.rooms, kept);
      if (map.canPlace(p)) {
        kept.add(p);
        continue;
      }
      final room = houseRooms.where((r) => state.rooms.contains(r.id) && r.hasFloor(p.x, p.y)).firstOrNull;
      HousePlacement? best;
      var bestD = 1 << 30;
      if (room != null) {
        for (var y = room.floorTop; y <= room.floorBottom; y++) {
          for (var x = room.left; x <= room.right; x++) {
            final d = (x - p.x).abs() + (y - p.y).abs();
            if (d >= bestD) continue;
            final q = p.copyWith(x: x, y: y);
            if (map.canPlace(q)) {
              best = q;
              bestD = d;
            }
          }
        }
      }
      if (best != null) kept.add(best);
    }
    // 놓은 순서는 그대로(나중에 놓은 가구를 먼저 고르는 규칙이 있다).
    final idx = {for (var i = 0; i < state.house.length; i++) state.house[i].key: i};
    kept.sort((a, b) => idx[a.key]!.compareTo(idx[b.key]!));
    state.house
      ..clear()
      ..addAll(kept);
  }

  /// 걸려 있는 가훈 액자가 있나.
  bool get mottoHung => state.wall.values.any((v) => wallItemById(v)?.motto ?? false);

  /// 가진 개수(예전 저장본은 산 장식을 1개로 본다).
  int wallCount(String id) {
    final n = state.wallOwned[id];
    if (n != null) return n;
    if (id == freeMottoId) return 1;
    final w = wallItemById(id);
    return w != null && state.owned.contains(w.ownKey) ? 1 : 0;
  }

  /// 벽에 걸린 개수.
  int wallHungCount(String id) => state.wall.values.where((v) => v == id).length;

  bool ownsWall(WallItem w) => wallCount(w.id) > 0;

  /// 하나 더 산다(여러 개 가질 수 있다).
  Future<bool> buyWall(String id) async {
    final w = wallItemById(id);
    if (w == null || state.seeds < w.price) return false;
    state.seeds -= w.price;
    state.wallOwned[id] = wallCount(id) + 1;
    Analytics.log('purchase', {'kind': 'wall', 'id': id, 'price': w.price});
    state.owned.add(w.ownKey);
    await _commit();
    return true;
  }

  /// [slot] 자리에 건다. 같은 장식이 이미 거기 있으면 뗀다.
  /// 가진 개수만큼 다 걸려 있으면 처음 건 것을 옮겨 온다.
  Future<void> hangWall(String id, String slot) async {
    final w = wallItemById(id);
    if (w == null || !ownsWall(w)) return;
    final s = houseWallSlotById(slot);
    if (s == null || !roomOpen(s.room)) return;
    if (state.wall[slot] == id) {
      state.wall.remove(slot);
    } else {
      // 옮겨 갈 장식은 빼고 자리가 넉넉한지 본다.
      final moving = wallHungCount(id) >= wallCount(id) ? state.wall.entries.firstWhere((e) => e.value == id).key : null;
      final rest = {for (final e in state.wall.entries) if (e.key != moving) e.key: e.value};
      if (!houseCanHang(rest, state.rooms, id, slot)) return;
      if (wallHungCount(id) >= wallCount(id)) {
        final first = state.wall.entries.firstWhere((e) => e.value == id).key;
        state.wall.remove(first);
      }
      state.wall[slot] = id;
    }
    await _commit();
  }

  /// 거실 다짐 액자 자리의 액자를 바꾼다(액자는 그 자리에 하나뿐). 이미 그 액자면 false.
  Future<bool> setMottoFrame(String id) async {
    final w = wallItemById(id);
    if (w == null || !w.motto || !ownsWall(w)) return false;
    if (state.wall[mottoSlotId] == id) return false;
    state.wall.removeWhere((k, v) => v == id);
    state.wall[mottoSlotId] = id;
    await _commit();
    return true;
  }

  /// 걸린 장식 하나를 다른 벽 칸으로 옮긴다(끌어서 옮기기).
  Future<bool> moveWall(String from, String to) async {
    final id = state.wall[from];
    if (id == null || from == to) return false;
    final rest = {for (final e in state.wall.entries) if (e.key != from) e.key: e.value};
    if (!houseCanHang(rest, state.rooms, id, to)) return false;
    state.wall
      ..remove(from)
      ..[to] = id;
    await _commit();
    return true;
  }

  /// 벽 장식을 뗀다. [slot]을 주면 그 자리 하나만, 없으면 걸린 것 모두.
  Future<void> takeDownWall(String id, {String? slot}) async {
    state.wall.removeWhere((k, v) => v == id && (slot == null || k == slot));
    await _commit();
  }

  /// [slot]에 걸린 다른 장식을 떼고 [id]를 건다(뗀 것은 가진 채로 남는다). 그래도 안 맞으면 그대로 두고 false.
  Future<bool> replaceWall(String id, String slot) async {
    final other = state.wall[slot];
    if (other == null || other == id || (wallItemById(other)?.motto ?? true)) return false;
    final rest = Map.of(state.wall)..remove(slot);
    if (!houseCanHang(rest, state.rooms, id, slot)) return false;
    state.wall.remove(slot);
    await hangWall(id, slot);
    return true;
  }

  /// 지금 집 모습(되돌리기용).
  HouseLayout houseLayout() =>
      HouseLayout(house: state.house, wall: state.wall, papers: state.roomThemes, floors: state.roomFloors);

  /// 집 모습을 [l]로 되돌린다. 산 물건·씨앗은 그대로고, 그사이 없어진 물건이나 안 지은 방 것은 건너뛴다.
  Future<void> restoreHouseLayout(HouseLayout l) async {
    state.house
      ..clear()
      ..addAll([for (final p in l.house) if (owns(p.key)) p.copyWith()]);
    state.wall
      ..clear()
      ..addAll({for (final e in l.wall.entries) if (wallCount(e.value) > 0 && roomOpen(houseWallSlotById(e.key)?.room ?? -1)) e.key: e.value});
    state.roomThemes
      ..clear()
      ..addAll(l.papers);
    state.roomFloors
      ..clear()
      ..addAll(l.floors);
    await _commit();
  }

  String? wallSlotOf(String id) {
    for (final e in state.wall.entries) {
      if (e.value == id) return e.key;
    }
    return null;
  }

  // ---------- 알 상점·펫 바꾸기 ----------
  static String eggKey(Species s) => 'egg_${s.name}';

  /// 이 종을 가지고 있나(지금 키우는 종, 산 알, 쉬고 있는 펫).
  /// 새싹이는 처음 친구라 언제든 다시 데려올 수 있다.
  bool ownsEgg(Species s) =>
      s == Species.sprout ||
      state.species == s || state.owned.contains(eggKey(s)) || state.parked.containsKey(s.name);

  /// 알 상점은 새싹이가 꽃을 피우면 열린다. 새싹이로 시작하지 않은 예전 저장본·시험 모드는 바로 열림.
  bool get eggShopOpen {
    if (state.testMode) return true;
    final sproutBest = state.dex[Species.sprout.name];
    if (sproutBest == null) return true;
    return sproutBest >= Species.sprout.lastStage;
  }

  /// 씨앗으로 알을 사고 바로 그 알을 키운다. 지금 펫은 쉬러 가고 성장은 그대로 남는다.
  Future<bool> buyEgg(Species s) async {
    if (s == Species.sprout || ownsEgg(s) || !eggShopOpen || state.seeds < s.eggPrice) return false;
    state.seeds -= s.eggPrice;
    state.owned.add(eggKey(s));
    Analytics.log('purchase', {'kind': 'egg', 'id': s.name, 'price': s.eggPrice});
    return switchPet(s);
  }

  /// 가진 펫으로 바꾼다. 지금 펫의 햇살·갈래·이름은 맡아 두었다가 돌아오면 그대로 이어진다.
  Future<bool> switchPet(Species s) async {
    final cur = state.species;
    if (cur == s) return true;
    if (!ownsEgg(s)) return false;
    if (cur != null) {
      state.parked[cur.name] = {
        'sun': state.sunshine,
        if (state.branch != null) 'branch': state.branch!.name,
        if (state.petName != null) 'name': state.petName,
        if (state.petSince != null) 'since': state.petSince,
      };
      final open = _openPetEntry;
      if (open != null) {
        open['to'] = todayKey;
        open['stage'] = '$stage';
      }
    }
    final back = state.parked.remove(s.name);
    state
      ..species = s
      ..sunshine = (back?['sun'] as int?) ?? 0
      ..branch = back?['branch'] == null ? null : TaskCategory.fromName(back!['branch'] as String)
      ..petName = (back?['name'] as String?) ?? s.defaultPetName
      ..petSince = (back?['since'] as String?) ?? todayKey;
    // 오늘 쉬러 갔다가 오늘 돌아오면 쉬기 전 줄을 이어 쓴다(같은 펫이 여러 줄로 나뉘지 않게).
    final last = state.petLog.where((e) => e['sp'] == s.name).lastOrNull;
    if (last != null && last['to'] == todayKey) {
      last
        ..remove('to')
        ..remove('stage');
    } else {
      state.petLog.add({'sp': s.name, 'name': state.petName!, 'from': todayKey});
    }
    await _commit();
    return true;
  }

  /// 장기 알이 작은 변화를 지났으면 씨앗을 주고 펫이 한마디 한다. 새로 지난 번호(없으면 0).
  int _passLongSteps(int before) {
    final sp = state.species;
    if (sp == null || !sp.isLong) return 0;
    final now = sp.longStepFor(state.sunshine);
    if (now <= before) return 0;
    _gainSeeds((now - before) * Rules.longStepSeeds);
    _greeting = tr('한 걸음 더 자랐어! ({p0}/{p1})', {'p0': now, 'p1': Species.longSteps});
    return now;
  }

  /// 지금 펫이 장기 알이면 지난 작은 변화 수.
  int get longStep => state.species?.longStepFor(state.sunshine) ?? 0;

  // ---------- 간식 ----------
  int get snacksLeftToday => snacksPerDay - (state.snackLog[todayKey] ?? 0);

  /// 오늘 무료 간식을 아직 안 먹었나.
  bool get freeSnackReady => state.freeSnackDay != todayKey;

  /// 이 간식을 지금 줄 수 있나(무료는 하루 1번, 나머지는 하루 3번·씨앗).
  bool canFeed(Snack s) => s.free ? freeSnackReady : snacksLeftToday > 0 && state.seeds >= s.price;

  /// 간식을 사서 먹인다. 씨앗이 모자라거나 오늘 3번을 다 먹었으면 null.
  Future<FeedResult?> feed(String snackId) async {
    final s = snackById(snackId);
    if (s == null || !canFeed(s)) return null;
    final before = stage;
    state.seeds -= s.price;
    Analytics.log('purchase', {'kind': 'snack', 'id': s.id, 'price': s.price});
    final stepBefore = state.species?.longStepFor(state.sunshine) ?? 0;
    state.sunshine += s.sunshine;
    _passLongSteps(stepBefore);
    final today = todayKey;
    if (s.free) {
      state.freeSnackDay = today;
    } else {
      state.snackLog[today] = (state.snackLog[today] ?? 0) + 1;
      state.snackLog.removeWhere((k, _) => k.compareTo(dayKey(addDays(DateTime.parse(today), -7))) < 0);
    }
    TaskCategory? newBranch;
    if (state.branch == null && stage >= Species.branchStage) {
      newBranch = decideBranch(minutesByCategory());
      state.branch = newBranch;
    }
    await _commit();
    return FeedResult(snack: s, stageBefore: before, stageAfter: stage, newBranch: newBranch);
  }

  // ---------- 방 테마 ----------
  RoomTheme get roomTheme => roomThemeById(state.room);
  bool ownsTheme(RoomTheme t) => t.price == 0 || state.owned.contains(t.ownKey);

  /// 방의 테마(기본은 'basic').
  String themeOfRoom(int roomId) => state.roomThemes[roomId] ?? 'basic';

  /// 씨앗으로 테마를 사고 [roomId] 방에 바로 바른다. 씨앗이 모자라면 false.
  Future<bool> buyTheme(String id, {int roomId = startRoomId}) async {
    final t = roomThemeById(id);
    if (t.id != id) return false;
    if (!ownsTheme(t)) {
      if (state.seeds < t.price) return false;
      state.seeds -= t.price;
      state.owned.add(t.ownKey);
      Analytics.log('purchase', {'kind': 'theme', 'id': id, 'price': t.price});
    }
    return applyTheme(id, roomId: roomId);
  }

  /// 가진 테마를 열린 방에 바른다(한 번 산 테마는 모든 방에 쓸 수 있다).
  Future<bool> applyTheme(String id, {int roomId = startRoomId}) async {
    final t = roomThemeById(id);
    if (t.id != id || !ownsTheme(t) || !roomOpen(roomId)) return false;
    if (id == 'basic') {
      state.roomThemes.remove(roomId);
      state.roomFloors.remove(roomId);
    } else {
      state.roomThemes[roomId] = id;
      state.roomFloors[roomId] = id;
    }
    state.room = id;
    await _commit();
    return true;
  }

  /// 방의 바닥(기본은 'basic').
  String floorOfRoom(int roomId) => state.roomFloors[roomId] ?? 'basic';

  /// 벽지·바닥 하나를 가졌나: 따로 샀거나, 같은 테마 세트를 샀거나.
  bool ownsSkin(HouseSkin s) => s.price == 0 || state.owned.contains(s.ownKey) || state.owned.contains('theme_${s.id}');

  /// 씨앗으로 벽지(또는 바닥)를 사서 [roomId] 방에 바로 바른다.
  Future<bool> buySkin(String id, {required bool floor, int roomId = startRoomId}) async {
    final sk = houseSkinById(id, floor: floor);
    if (sk == null || !roomOpen(roomId)) return false;
    if (!ownsSkin(sk)) {
      if (state.seeds < sk.price) return false;
      state.seeds -= sk.price;
      state.owned.add(sk.ownKey);
      Analytics.log('purchase', {'kind': floor ? 'floor' : 'paper', 'id': id, 'price': sk.price});
    }
    return applySkin(id, floor: floor, roomId: roomId);
  }

  /// 가진 벽지(또는 바닥)를 열린 방 하나에만 바른다.
  Future<bool> applySkin(String id, {required bool floor, int roomId = startRoomId}) async {
    final sk = houseSkinById(id, floor: floor);
    if (sk == null || !ownsSkin(sk) || !roomOpen(roomId) || !houseRoomById(roomId).themeable) return false;
    final m = floor ? state.roomFloors : state.roomThemes;
    if (id == 'basic') {
      m.remove(roomId);
    } else {
      m[roomId] = id;
    }
    await _commit();
    return true;
  }

  // ---------- 특별한 날 ----------
  /// 오늘의 특별한 날(없으면 null).
  DayEvent? get eventToday =>
      eventOn(clock(), birthday: state.birthday, petSince: state.petSince, petName: state.petName ?? tr('펫'));

  /// 받은 선물을 적는 이름. 함께한 날 선물은 펫마다 따로다(둘째 펫의 100일이 빠지지 않게).
  String _eventKey(DayEvent e) => '${clock().year}-${e.id}${e.id.startsWith('pet-') ? '-${state.species?.name}' : ''}';

  /// 오늘 특별한 날 선물을 아직 안 받았나.
  bool get eventGiftReady {
    final e = eventToday;
    return e != null && state.species != null && !state.eventsClaimed.contains(_eventKey(e));
  }

  /// 특별한 날 선물(씨앗)을 받는다. 받은 씨앗(이미 받았으면 0).
  Future<int> claimEvent() async {
    final e = eventToday;
    if (e == null || !eventGiftReady) return 0;
    state.eventsClaimed.add(_eventKey(e));
    _gainSeeds(e.seeds);
    await _commit();
    return e.seeds;
  }

  Future<void> setBirthday(String? mmdd) async {
    state.birthday = mmdd;
    await _commit();
  }

  // ---------- 열매 글귀 ----------
  /// [day]의 글귀(아직 안 땄으면 null).
  String? fortuneOn(String day) {
    final i = state.fortunes[day];
    return i == null || i >= fortunes.length ? null : tr(fortunes[i]);
  }

  /// 하루 마감 열매를 딴다: 그날 글귀가 없으면 아직 안 본 글귀 중 하나를 고른다.
  Future<String> takeFortune(String day) async {
    final had = fortuneOn(day);
    if (had != null) return had;
    final seen = state.fortunes.values.toSet();
    final fresh = [for (var i = 0; i < fortunes.length; i++) if (!seen.contains(i)) i];
    final pool = fresh.isEmpty ? List.generate(fortunes.length, (i) => i) : fresh;
    final pick = pool[math.Random().nextInt(pool.length)];
    state.fortunes[day] = pick;
    await _commit();
    return tr(fortunes[pick]);
  }

  /// 지금 펫이 다 자랐나(더 쌓이는 햇살은 쓸 데가 없어 화면에서 숨긴다).
  bool get grownUp {
    final sp = state.species;
    return sp != null && sp.nextThreshold(state.sunshine) == null;
  }

  /// 모은 글귀(최근 날부터).
  List<(String, String)> get fortuneLog {
    final days = state.fortunes.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final d in days) if (fortuneOn(d) case final f?) (d, f)];
  }

  // ---------- 여러 방 집 ----------
  HouseMap get houseMap => HouseMap(state.rooms, state.house);

  bool roomOpen(int id) => state.rooms.contains(id);

  /// 집에서 같이 사는 펫. 사용자 결정(12-18): 집에는 한 번에 키우는 펫 하나만 둔다(쉬는 애들은 도감에).
  /// 친구에게 보일 내 집 카드. 할 일 이름·다짐은 공개 설정을 켰을 때만 담는다.
  HouseCard? myHouseCard() {
    final sp = state.species;
    if (sp == null) return null;
    final share = state.friendShareTitle;
    final a = state.active;
    final t = a == null ? null : taskById(a.taskId);
    final name = (state.petName ?? '').trim();
    return HouseCard(
      name: name.isEmpty ? sp.defaultPetName : name,
      species: sp,
      stage: stage,
      motto: share ? state.goal : null,
      house: state.house,
      rooms: state.rooms,
      roomThemes: state.roomThemes,
      roomFloors: state.roomFloors,
      wall: state.wall,
      activity: a == null || a.breakStart != null ? null : (t?.category ?? TaskCategory.life),
      title: share && a != null ? t?.title : null,
      // 쉰 시간만큼 늦춰, 친구에게 보이는 '몇 분째'가 집중한 시간과 같게 한다.
      since: a?.start.add(Duration(seconds: math.max(a.pausedSeconds, 0))),
      todayMinutes: creditedToday,
      streak: streak,
      updated: clock(),
      day: state.friendShareClock ? todayKey : null,
      parts: state.friendShareClock ? _clockHours(todayKey) : const [],
      goal: todayGoalMinutes == 0 ? null : (goalCreditedToday / todayGoalMinutes).clamp(0.0, 1.0),
    );
  }

  /// 그날 끝낸 기록을 시계 시각(0~24)으로. 자정을 넘긴 부분은 0~4시 자리로 나눈다.
  List<(double, double, TaskCategory)> _clockHours(String day) {
    final d0 = DateTime.parse(day);
    double h(DateTime t) => clockHoursFrom(d0, t);
    final out = <(double, double, TaskCategory)>[];
    for (final (s, e, cat, _) in timeBlocksOn(day)) {
      final a = h(s), b = h(e);
      if (b <= 24) {
        out.add((a, b, cat));
      } else if (a >= 24) {
        out.add((a - 24, b - 24, cat));
      } else {
        out
          ..add((a, 24, cat))
          ..add((0, b - 24, cat));
      }
    }
    return out;
  }

  /// 앱 언어를 정한다. 저장한 것이 없으면 기기 언어.
  void applyLang() {
    setAppLang(AppLang.fromCode(state.lang) ?? (deviceLang == null ? AppLang.ko : langForDevice(deviceLang!())));
  }

  /// 설정에서 언어 바꾸기. null이면 기기 언어를 따른다.
  Future<void> setLang(String? code) async {
    if (code != state.lang) Analytics.log('lang_change', {'to': code ?? 'device'});
    state.lang = code;
    _switchLang();
    await _commit();
  }

  /// 앱을 켜 둔 채 휴대폰 언어가 바뀌었을 때.
  Future<void> deviceLangChanged() async {
    if (state.lang != null) return;
    final before = appLang;
    _switchLang();
    if (appLang != before) await _commit();
  }

  /// 언어를 바꾸고, 따로 짓지 않은 펫 이름(종 이름 그대로)도 새 언어로 옮긴다.
  void _switchLang() {
    final was = {for (final s in Species.values) s.name: s.defaultPetName};
    applyLang();
    String? now(String? sp, Object? name) => sp != null && name != null && was[sp] == name ? Species.fromName(sp).defaultPetName : null;
    state.petName = now(state.species?.name, state.petName) ?? state.petName;
    for (final e in state.parked.entries) {
      if (now(e.key, e.value['name']) case final n?) e.value['name'] = n;
    }
    for (final e in state.petLog) {
      if (now(e['sp'], e['name']) case final n?) e['name'] = n;
    }
    for (final g in state.goalsDone) {
      if (g['pets'] == null) continue;
      g['pets'] = PetMark.encodeList([
        for (final p in PetMark.parseList(g['pets'])) PetMark(p.species, now(p.species.name, p.name) ?? p.name, p.stage),
      ]);
    }
  }

  /// 친구 기능을 시작했나(무엇이 보이는지 읽고 '시작하기'를 누른 뒤).
  bool get friendsOn => hintSeen('friendsOn');

  Future<void> setFriendsOn(bool on) async {
    if (on) return markHint('friendsOn');
    if (state.owned.remove('hint:friendsOn')) await _commit();
  }

  Future<void> setFriendShareTitle(bool on) async {
    state.friendShareTitle = on;
    await _commit();
  }

  Future<void> setFriendShareClock(bool on) async {
    state.friendShareClock = on;
    await _commit();
  }

  List<(Species, int)> get housemates => const [];

  /// 키우다 쉬고 있는 펫들(예전 '집 친구'). 지금은 집에 나오지 않는다.
  List<(Species, int)> get parkedPets => [
        for (final e in state.parked.entries)
          if (Species.fromName(e.key) case final s when s != state.species)
            (s, s.stageFor((e.value['sun'] as int?) ?? 0)),
      ];

  /// 다음 방을 붙인다(씨앗). 정해진 순서대로만, 준비 중인 방은 못 붙인다.
  Future<bool> buyRoom(int id) async {
    final r = houseRoomById(id);
    if (r.soon || roomOpen(id) || state.seeds < r.price || houseNextRoom(state.rooms)?.id != id) return false;
    state.seeds -= r.price;
    state.rooms.add(id);
    Analytics.log('purchase', {'kind': 'room', 'id': '$id', 'price': r.price});
    _fitHouseWindows();
    _clearNewDoors();
    await _commit();
    return true;
  }

  /// 기본 창문은 벽 장식으로 다룬다. 새로 생긴 바깥 벽 창문 자리에 하나씩 달아 주고(가진 개수도 늘림),
  /// 위에 방이 붙어 안쪽 벽이 된 자리의 기본 창문은 뗀다(가진 개수는 그대로라 다시 걸 수 있다).
  /// 한 번 준 자리는 기억해 두어, 사용자가 뗀 창문을 다시 달지 않는다.
  /// 예전 저장본에서 문 자리로 나뉜 줄 장식 자리에 걸린 줄 장식은, 문이 아직 벽이면 이어진 첫 자리로 옮긴다.
  void _mergeGarlands() {
    for (final e in state.wall.entries.toList()) {
      final s = houseWallSlotById(e.key);
      if (s == null || !s.garland || houseGarlandSlot(s, state.rooms) != null) continue;
      state.wall.remove(e.key);
      for (final t in houseWallSlots) {
        if (t.room != s.room || !t.garland || state.wall.containsKey(t.id)) continue;
        if (houseCanHang(state.wall, state.rooms, e.value, t.id)) {
          state.wall[t.id] = e.value;
          break;
        }
      }
    }
  }

  void _fitHouseWindows() {
    final outward = {for (final (slot, _) in houseWindowsFor(state.rooms)) slot};
    for (final e in state.wall.entries.toList()) {
      final s = houseWallSlotById(e.key);
      if (e.value == houseWindowId && s != null && !outward.contains(e.key) && _windowSlotUsed(e.key)) {
        state.wall.remove(e.key);
        continue;
      }
      // 새 방으로 난 문을 가리는 장식은 내린다(가진 개수는 그대로).
      final rest = Map.of(state.wall)..remove(e.key);
      if (s != null && !houseCanHang(rest, state.rooms, e.value, e.key)) state.wall.remove(e.key);
    }
    var count = wallCount(houseWindowId);
    for (final slot in outward) {
      // 공짜 창문은 처음 방에만(12-23 사용자: 방 넓힐 때 공짜 창문 달지 마).
      if (houseWallSlotById(slot)?.room != startRoomId) continue;
      final key = 'winGiven:$slot';
      if (state.owned.contains(key)) continue;
      state.owned.add(key);
      count++;
      if (!state.wall.containsKey(slot) && houseCanHang(state.wall, state.rooms, houseWindowId, slot)) state.wall[slot] = houseWindowId;
    }
    state.wallOwned[houseWindowId] = count;
  }

  bool _windowSlotUsed(String slot) => state.owned.contains('winGiven:$slot');

  /// [key]는 놓인 가구 이름('plant', 'plant#2' …).
  HousePlacement? placementOf(String key) {
    for (final p in state.house) {
      if (p.key == key) return p;
    }
    return null;
  }

  /// 가진 가구를 집 칸 (x, y)에 놓거나 옮긴다. 놓을 수 없으면 false.
  Future<bool> place(String key, int x, int y, {int? rot}) async {
    final itemId = furnitureKeyParts(key).$1;
    if (!owns(key) || !hasHouseArt(itemId)) return false;
    final existing = placementOf(key);
    final p = HousePlacement.ofKey(key, x: x, y: y, rot: rot ?? existing?.rot ?? houseDefaultRot(itemId));
    if (!houseMap.canPlace(p, ignore: existing)) return false;
    if (existing != null) state.house.remove(existing);
    state.house.add(p);
    await _commit();
    return true;
  }

  /// 놓인 가구를 다음 방향으로 돌린다. 차지하는 칸이 바뀌면 아래 가운데를 기준으로 맞추고,
  /// 그 자리에 안 맞으면 다음 방향을 시도한다. 하나도 안 되면 false.
  Future<bool> rotate(String key) async {
    final p = placementOf(key);
    if (p == null) return false;
    final itemId = p.itemId;
    final n = houseTurnCount(itemId);
    for (final k in houseFrontBackOnly(itemId) ? const [2] : [for (var k = 1; k < n; k++) k]) {
      final r = (p.rot + k) % n;
      final t = p.copyWith(rot: r);
      // 아래 가운데를 유지한다.
      final cx = p.x + p.w / 2, by = p.y + p.h;
      final cand = t.copyWith(x: (cx - t.w / 2).round(), y: by - t.h);
      for (final c in [cand, t]) {
        if (houseMap.canPlace(c, ignore: p)) {
          p
            ..rot = c.rot
            ..x = c.x
            ..y = c.y;
          await _commit();
          return true;
        }
      }
    }
    return false;
  }

  Future<void> putAway(String key) async {
    state.house.removeWhere((p) => p.key == key);
    await _commit();
  }

  // ---------- 시험용 ----------
  Future<void> setTestMode(bool on) async {
    if (state.testMode == on) return;
    state.testMode = on;
    await _commit();
  }

  /// 종을 바꾸고 단계에 맞춰 햇살을 정한다(그 단계에 막 올라선 값).
  Future<void> debugSetPet(Species species, int stage) async {
    state.species = species;
    final th = species.thresholds;
    state.sunshine = stage <= 0 ? 0 : th[(stage - 1).clamp(0, th.length - 1)];
    if (stage < Species.branchStage) {
      state.branch = null;
    } else {
      state.branch ??= TaskCategory.study;
    }
    await _commit();
  }

  Future<void> debugSetBranch(TaskCategory? b) async {
    state.branch = b;
    await _commit();
  }

  /// 시험용: 어제까지 [days]일 연속 출석한 상태로 만들고 오늘 도장은 지운다(오늘 마감을 다시 해 볼 수 있게).
  Future<void> debugSetStreak(int days) async {
    final today = DateTime.parse(todayKey);
    state.stamps
      ..clear()
      ..addAll([for (var i = 1; i <= days; i++) dayKey(addDays(today, -i))]);
    await _commit();
  }

  Future<void> debugAddSeeds(int n) async {
    state.seeds += n;
    await _commit();
  }

  Future<void> debugOwnAll() async {
    state.owned
      ..addAll(furnitureCatalog.map((f) => f.id))
      ..addAll(roomThemes.map((t) => t.ownKey))
      ..addAll([...houseWallpapers, ...houseFloors].map((s) => s.ownKey));
    await _commit();
  }

  Future<void> debugResetRoom() async {
    state.owned
      ..clear()
      ..addAll(starterOwned());
    state.placements
      ..clear()
      ..addAll(starterLayout());
    state.house
      ..clear()
      ..addAll(starterHouse());
    state.rooms
      ..clear()
      ..add(startRoomId);
    state.room = 'basic';
    state.roomThemes.clear();
    state.roomFloors.clear();
    await _commit();
  }

  int vacationsUsedInMonth(DateTime month) => state.vacations
      .where((k) => k.startsWith('${dayKey(month).substring(0, 7)}-'))
      .length;

  /// 휴가를 지정하거나 해제한다. 횟수 제한은 없다(12-15 사용자). 휴가일은 출석을 끊지 않지만 더하지도 않는다.
  Future<bool> toggleVacation(DateTime day) async {
    final k = dayKey(day);
    if (state.vacations.remove(k)) {
      await _commit();
      return true;
    }
    state.vacations.add(k);
    await _commit();
    return true;
  }
}

/// 백업 파일 요약(불러오기 전에 보여 준다).
class BackupInfo {
  BackupInfo({this.at, this.pet, required this.days, required this.minutes, required this.seeds, required this.state});
  final DateTime? at;
  final String? pet;
  final int days;
  final int minutes;
  final int seeds;
  final AppState state;
}
