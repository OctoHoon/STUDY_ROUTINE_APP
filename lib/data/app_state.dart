import 'dart:convert';

import '../domain/furniture.dart';
import '../domain/house.dart';
import '../domain/models.dart';
import '../domain/species.dart';

/// 기기에 저장하는 전체 상태.
class AppState {
  AppState({
    this.goal,
    this.species,
    this.petName,
    this.seeds = 0,
    this.sunshine = 0,
    this.branch,
    List<TaskItem>? tasks,
    List<SessionRecord>? sessions,
    this.active,
    Set<String>? stamps,
    Set<String>? vacations,
    Set<String>? feedbackDays,
    Map<String, String>? notes,
    Set<String>? owned,
    Map<String, int>? dex,
    Map<String, int>? snackLog,
    this.freeSnackDay,
    Map<String, Map<String, dynamic>>? parked,
    Map<String, String>? wall,
    Map<String, int>? wallOwned,
    List<Placement>? placements,
    List<HousePlacement>? house,
    Set<int>? rooms,
    Map<int, String>? roomThemes,
    Map<int, String>? roomFloors,
    Map<String, int>? fortunes,
    List<Map<String, String>>? goalsDone,
    Set<String>? eventsClaimed,
    Set<String>? doneEarly,
    Map<String, List<int>>? bonusLog,
    Map<String, List<int>>? perfectReady,
    Map<String, List<int>>? goalLog,
    Map<String, Map<String, int>>? checks,
    Set<String>? restDays,
    List<TaskItem>? retired,
    this.lastDay,
    this.seedDebt = 0,
    this.birthday,
    this.petSince,
    this.goalSince,
    List<Map<String, String>>? petLog,
    this.testMode = false,
    this.soundOn = true,
    this.musicOn = true,
    this.focusMusicOn = true,
    this.focusSound = 'music',
    this.houseCam = 'room',
    this.friendShareTitle = false,
    this.lang,
    this.friendShareClock = true,
    this.tutorialDone = true,
    this.entered = true,
    this.room = 'basic',
    this.reminderOn = true,
    this.reminderMinutes = 21 * 60 + 30,
  })  : tasks = tasks ?? [],
        sessions = sessions ?? [],
        stamps = stamps ?? {},
        vacations = vacations ?? {},
        feedbackDays = feedbackDays ?? {},
        notes = notes ?? {},
        wall = wall ?? {},
        wallOwned = wallOwned ?? {},
        owned = owned ?? starterOwned(),
        dex = dex ?? {},
        snackLog = snackLog ?? {},
        parked = parked ?? {},
        placements = placements ?? starterLayout(),
        house = house ?? starterHouse(),
        rooms = rooms ?? {startRoomId},
        roomThemes = roomThemes ?? {},
        roomFloors = roomFloors ?? {...?roomThemes},
        fortunes = fortunes ?? {},
        goalsDone = goalsDone ?? [],
        petLog = petLog ?? [],
        eventsClaimed = eventsClaimed ?? {},
        doneEarly = doneEarly ?? {},
        bonusLog = bonusLog ?? {},
        perfectReady = perfectReady ?? {},
        goalLog = goalLog ?? {},
        checks = checks ?? {},
        restDays = restDays ?? {},
        retired = retired ?? [];

  String? goal;
  Species? species;
  String? petName;
  int seeds;
  int sunshine;

  /// 정해진 진화 갈래. 청소년이 되기 전에는 null.
  TaskCategory? branch;
  final List<TaskItem> tasks;
  final List<SessionRecord> sessions;
  ActiveSession? active;

  /// 출석 도장을 받은 날(yyyy-MM-dd).
  final Set<String> stamps;

  /// 휴가로 지정한 날.
  final Set<String> vacations;

  /// "오늘은 못 했어요" 피드백을 남긴 날.
  final Set<String> feedbackDays;

  /// 날짜별 한 줄 일기(yyyy-MM-dd → 글).
  final Map<String, String> notes;

  /// 가진 가구 id.
  final Set<String> owned;

  /// 도감: 키워 본 종 이름 → 도달한 가장 높은 단계(0=알 … 4=어른).
  final Map<String, int> dex;

  /// 날짜별 간식 먹은 횟수(최근 며칠만 남긴다).
  final Map<String, int> snackLog;

  /// 무료 간식을 마지막으로 먹은 날.
  String? freeSnackDay;

  /// 쉬고 있는 펫: 종 이름 → {sun, branch, name}. 다른 알을 키우는 동안 성장 기록을 맡아 둔다.
  final Map<String, Map<String, dynamic>> parked;

  /// 방에 놓인 가구(예전 기울어진 방).
  final List<Placement> placements;

  /// 여러 방 집에 놓인 가구와 연 방.
  final List<HousePlacement> house;
  final Set<int> rooms;

  /// 방 id → 벽지·바닥 테마 id(없으면 기본). 테마는 한 번 사면 어느 방에나 쓴다.
  final Map<int, String> roomThemes;

  /// 방 id → 바닥 id(없으면 기본). 12-19부터 벽지(roomThemes)와 바닥을 따로 바른다.
  final Map<int, String> roomFloors;

  /// 날(하루 키) → 그날 열매에서 나온 글귀 번호(fortunes.dart).
  final Map<String, int> fortunes;

  /// 이룬 목표들({goal, day}).
  final List<Map<String, String>> goalsDone;

  /// 받은 특별한 날 선물('<연도>-<id>').
  final Set<String> eventsClaimed;

  /// 목표보다 일찍 끝내 '다 했어요'로 달성한 할 일('날|할 일 id', 12-20).
  final Set<String> doneEarly;

  /// 준 보너스 기록: '날|할 일 id'(목표 보너스)·'날|*'(완벽한 하루)·'날|!'(복귀 선물) → [씨앗, 햇살].
  /// 하루에 한 번씩만 주고, 기록을 지우면 준 만큼만 돌려받으려고 둔다(12-24). 최근 며칠만 남긴다.
  final Map<String, List<int>> bonusLog;

  /// 할 일을 모두 해서 하루 마감 때 받을 보너스: 날 → [씨앗, 햇살]. 마감을 잊으면 다음에 열 때 준다.
  final Map<String, List<int>> perfectReady;

  /// 체크만 하는 할 일을 한 날: 날 → {할 일 id: 체크한 시각(자정부터 분)}.
  final Map<String, Map<String, int>> checks;

  /// 기록한 날의 목표: 날 → [목표 분, 목표에 쓴 분]. 나중에 할 일을 고쳐도 지난 달성은 그대로 둔다.
  /// 체크만 하는 할 일뿐인 날은 [0, 기록한 분, 남은 체크 수].
  final Map<String, List<int>> goalLog;

  /// 할 일은 있지만 그 요일에 하는 것이 없어 쉰 날. 휴가처럼 연속 출석을 끊지 않는다.
  final Set<String> restDays;

  /// 지운 할 일 중 기록이 남은 것(지난 기록에 이름과 분류를 보여 주려고).
  final List<TaskItem> retired;

  /// 앱이 마지막으로 본 하루.
  String? lastDay;

  /// 이미 쓴 씨앗이라 기록을 지울 때 못 돌려받은 몫. 다음에 받는 씨앗에서 뺀다.
  int seedDebt;

  /// 내 생일('MM-DD', 선택).
  String? birthday;

  /// 지금 펫을 처음 맞은 날('yyyy-MM-dd').
  String? petSince;

  /// 지금 가훈을 건 날('yyyy-MM-dd').
  String? goalSince;

  /// 함께한 펫 기록({sp, name, from, to?, stage?}). 펫을 바꿀 때마다 한 줄씩.
  final List<Map<String, String>> petLog;

  /// 시험용 탭을 보여 줄지(?test=1 로 켠다).
  bool testMode;

  /// 효과음 켜기.
  bool soundOn;

  /// 배경음 켜기.
  bool musicOn;

  /// 기록하는 동안 활동별 음악(공부·운동·취미·생활). 기본 켜짐.
  bool focusMusicOn;

  /// 기록 중 소리: music(활동 음악)·fire·rain·birds·waves.
  String focusSound;

  /// 집 화면 시점: room(방 하나씩)·follow(펫 따라가기)·free(손가락으로 둘러보기).
  String houseCam;

  /// 친구에게 할 일 이름과 다짐도 보여 줄지(기본은 '학습 중'처럼 분류만).
  bool friendShareTitle;

  /// 앱 언어('ko'·'en'). 없으면 기기 언어를 따른다.
  String? lang;

  /// 친구에게 오늘 시계(몇 시에 어떤 분류를 했는지)를 보여 줄지.
  bool friendShareClock;

  /// 첫 실행 안내(새싹이 튜토리얼)를 마쳤는지. 예전 저장본은 마친 것으로 본다.
  bool tutorialDone;

  /// 처음 집에 들어오는 장면을 봤는가(예전 저장본은 true).
  bool entered;

  /// 벽 장식: 자리 id(L1·R2 등) → 벽 장식 id.
  final Map<String, String> wall;

  /// 벽 장식 id → 가진 개수(여러 개 사서 여러 방에 걸 수 있다).
  final Map<String, int> wallOwned;

  /// 지금 쓰는 방 테마 id.
  String room;

  /// 저녁 하루 마감 알림(하루 한 번).
  bool reminderOn;

  /// 알림 시각(자정부터 분). 기본 21:30.
  int reminderMinutes;

  /// 불러올 때 깨져서 뺀 줄 수(저장하지 않는다). 0보다 크면 저장소가 원본을 따로 남긴다.
  int dropped = 0;

  bool get onboarded => goal != null && species != null;

  String toJsonString() => jsonEncode({
        'v': 1,
        'goal': goal,
        'species': species?.name,
        'petName': petName,
        'seeds': seeds,
        'sunshine': sunshine,
        'branch': branch?.name,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'active': active?.toJson(),
        'stamps': stamps.toList(),
        'vacations': vacations.toList(),
        'feedbackDays': feedbackDays.toList(),
        'notes': notes,
        'owned': owned.toList(),
        if (dex.isNotEmpty) 'dex': dex,
        if (snackLog.isNotEmpty) 'snacks': snackLog,
        if (freeSnackDay != null) 'freeSnack': freeSnackDay,
        if (parked.isNotEmpty) 'parked': parked,
        if (wall.isNotEmpty) 'wall': wall,
        if (wallOwned.isNotEmpty) 'wallN': wallOwned,
        'placements': placements.map((p) => p.toJson()).toList(),
        'house4': house.map((p) => p.toJson()).toList(),
        'rooms': rooms.toList(),
        if (fortunes.isNotEmpty) 'fortunes': fortunes,
        if (goalsDone.isNotEmpty) 'goalsDone': goalsDone,
        if (eventsClaimed.isNotEmpty) 'events': eventsClaimed.toList(),
        if (doneEarly.isNotEmpty) 'doneEarly': doneEarly.toList(),
        if (bonusLog.isNotEmpty) 'bonusLog': bonusLog,
        if (perfectReady.isNotEmpty) 'perfectReady': perfectReady,
        if (goalLog.isNotEmpty) 'goalLog': goalLog,
        if (checks.isNotEmpty) 'checks': checks,
        if (restDays.isNotEmpty) 'restDays': restDays.toList(),
        if (retired.isNotEmpty) 'retired': retired.map((t) => t.toJson()).toList(),
        if (lastDay != null) 'lastDay': lastDay,
        if (seedDebt > 0) 'seedDebt': seedDebt,
        if (birthday != null) 'birthday': birthday,
        if (petSince != null) 'petSince': petSince,
        if (goalSince != null) 'goalSince': goalSince,
        if (petLog.isNotEmpty) 'petLog': petLog,
        if (roomThemes.isNotEmpty) 'roomThemes': {for (final e in roomThemes.entries) '${e.key}': e.value},
        // 빈 맵이어도 적어 둔다: 키가 없으면 예전 저장본으로 보고 벽지 테마를 바닥에도 바른다.
        'roomFloors': {for (final e in roomFloors.entries) '${e.key}': e.value},
        if (testMode) 'test': true,
        if (!soundOn) 'sound': false,
        if (!musicOn) 'music': false,
        if (!focusMusicOn) 'focusMusic3': false,
        if (focusSound != 'music') 'focusSound': focusSound,
        if (houseCam != 'room') 'houseCam': houseCam,
        if (friendShareTitle) 'fShareT': true,
        if (lang != null) 'lang': lang,
        if (!friendShareClock) 'fShareC': false,
        if (!tutorialDone) 'tutorial': false,
        if (!entered) 'entered': false,
        if (room != 'basic') 'room': room,
        if (!reminderOn) 'remind': false,
        if (reminderMinutes != 21 * 60 + 30) 'remindAt': reminderMinutes,
      });

  factory AppState.fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    var dropped = 0;
    // 한 줄이 깨졌다고 전체를 잃지 않게, 읽을 수 없는 줄만 빼고 센다.
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) {
      final out = <T>[];
      for (final e in (j[k] as List?) ?? const []) {
        try {
          out.add(f((e as Map).cast<String, dynamic>()));
        } catch (_) {
          dropped++;
        }
      }
      return out;
    }

    ActiveSession? active() {
      if (j['active'] == null) return null;
      try {
        return ActiveSession.fromJson((j['active'] as Map).cast<String, dynamic>());
      } catch (_) {
        dropped++;
        return null;
      }
    }

    Set<String> set(String k) => ((j[k] as List?) ?? []).cast<String>().toSet();
    // 거실·공부방을 넓히기 전 저장본(house3)은 컨트롤러가 칸을 옮긴다('widenOld').
    final houseKey = j['house4'] != null ? 'house4' : 'house3';
    final widen = houseKey == 'house3' && j['house3'] != null;
    return AppState(
      goal: j['goal'] as String?,
      species: j['species'] == null ? null : Species.fromName(j['species'] as String),
      petName: j['petName'] as String?,
      seeds: (j['seeds'] as int?) ?? 0,
      sunshine: (j['sunshine'] as int?) ?? 0,
      branch: j['branch'] == null ? null : TaskCategory.fromName(j['branch'] as String),
      tasks: list('tasks', TaskItem.fromJson),
      sessions: list('sessions', SessionRecord.fromJson),
      active: active(),
      stamps: set('stamps'),
      vacations: set('vacations'),
      feedbackDays: set('feedbackDays'),
      notes: ((j['notes'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as String)),
      // 상점 이전 저장본에는 없으므로 기본 가구와 기본 배치를 준다.
      testMode: (j['test'] as bool?) ?? false,
      snackLog: ((j['snacks'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as int)),
      freeSnackDay: j['freeSnack'] as String?,
      parked: ((j['parked'] as Map?) ?? {})
          .map((k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map))),
      dex: ((j['dex'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as int)),
      wall: ((j['wall'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as String)),
      wallOwned: ((j['wallN'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as int)),
      soundOn: (j['sound'] as bool?) ?? true,
      musicOn: (j['music'] as bool?) ?? true,
      // 12-15 사용자: 활동 중에도 음악은 나오되 끌 수 있게 → 기본 켜짐(예전 키는 버림).
      focusMusicOn: (j['focusMusic3'] as bool?) ?? true,
      focusSound: (j['focusSound'] as String?) ?? 'music',
      houseCam: (j['houseCam'] as String?) ?? 'room',
      friendShareTitle: (j['fShareT'] as bool?) ?? false,
      lang: j['lang'] as String?,
      friendShareClock: (j['fShareC'] as bool?) ?? true,
      tutorialDone: (j['tutorial'] as bool?) ?? true,
      entered: (j['entered'] as bool?) ?? true,
      room: (j['room'] as String?) ?? 'basic',
      reminderOn: (j['remind'] as bool?) ?? true,
      reminderMinutes: (j['remindAt'] as int?) ?? 21 * 60 + 30,
      owned: j['owned'] == null ? null : {...starterOwned(), ...set('owned'), if (widen) 'widenOld'},
      placements: j['placements'] == null
          ? null
          : list('placements', Placement.fromJson).nonNulls.toList(),
      house: j[houseKey] == null
          ? null
          : list(houseKey, HousePlacement.fromJson).nonNulls.toList(),
      rooms: j['rooms'] == null ? null : {startRoomId, ...((j['rooms'] as List).cast<int>())},
      eventsClaimed: j['events'] == null ? null : {...(j['events'] as List).cast<String>()},
      doneEarly: j['doneEarly'] == null ? null : {...(j['doneEarly'] as List).cast<String>()},
      bonusLog: ((j['bonusLog'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as List).cast<int>().toList())),
      perfectReady: ((j['perfectReady'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as List).cast<int>().toList())),
      goalLog: ((j['goalLog'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as List).cast<int>().toList())),
      checks: ((j['checks'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as Map).cast<String, int>())),
      restDays: set('restDays'),
      retired: list('retired', TaskItem.fromJson),
      lastDay: j['lastDay'] as String?,
      seedDebt: (j['seedDebt'] as int?) ?? 0,
      birthday: j['birthday'] as String?,
      petSince: j['petSince'] as String?,
      goalSince: j['goalSince'] as String?,
      petLog: j['petLog'] == null
          ? null
          : [for (final e in (j['petLog'] as List)) (e as Map).map((k, v) => MapEntry(k as String, '$v'))],
      goalsDone: j['goalsDone'] == null
          ? null
          : [for (final e in (j['goalsDone'] as List)) (e as Map).map((k, v) => MapEntry(k as String, '$v'))],
      fortunes: j['fortunes'] == null ? null : (j['fortunes'] as Map).map((k, v) => MapEntry(k as String, v as int)),
      roomThemes: j['roomThemes'] != null
          ? {for (final e in (j['roomThemes'] as Map).entries) int.parse(e.key as String): e.value as String}
          // 예전(방 하나) 테마는 침실에 그대로.
          : (j['room'] is String && j['room'] != 'basic' ? {startRoomId: j['room'] as String} : null),
      roomFloors: j['roomFloors'] != null
          ? {for (final e in (j['roomFloors'] as Map).entries) int.parse(e.key as String): e.value as String}
          : null,
    )..dropped = dropped;
  }
}
