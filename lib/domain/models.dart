import '../l10n/tr.dart';
enum TaskCategory {
  study('학습', '📚'),
  exercise('운동', '🏃'),
  hobby('취미', '🎨'),
  life('생활', '🧺');

  const TaskCategory(this.koLabel, this.icon);
  final String koLabel;
  String get label => tr('cat::$koLabel');
  final String icon;

  static TaskCategory fromName(String n) =>
      TaskCategory.values.firstWhere((c) => c.name == n, orElse: () => TaskCategory.life);
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.category,
    required this.targetMinutes,
    this.days = everyDay,
    this.check = false,
  });

  final String id;
  String title;
  TaskCategory category;
  int targetMinutes;

  /// 시간을 재지 않고 하루 한 번 체크만 하는 할 일(약 먹기 등, 12-30 사용자). 목표 분은 0이다.
  bool check;

  /// 하는 요일(월=1비트 … 일=64비트). 기본은 매일(12-20 점검: 주 3회 운동 같은 할 일).
  int days;
  static const everyDay = 127;

  bool onWeekday(int weekday) => days & (1 << (weekday - 1)) != 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'targetMinutes': targetMinutes,
        if (days != everyDay) 'days': days,
        if (check) 'check': true,
      };

  factory TaskItem.fromJson(Map<String, dynamic> j) => TaskItem(
        id: j['id'] as String,
        title: j['title'] as String,
        category: TaskCategory.fromName(j['category'] as String),
        targetMinutes: j['targetMinutes'] as int,
        days: (j['days'] as int?) ?? everyDay,
        check: (j['check'] as bool?) ?? false,
      );
}

/// 쉰 구간들을 저장용 글로(시작·끝 시각 짝의 목록).
List<List<String>> _breaksToJson(List<(DateTime, DateTime)> b) =>
    [for (final (s, e) in b) [s.toIso8601String(), e.toIso8601String()]];

List<(DateTime, DateTime)> _breaksFromJson(Object? j) => [
      for (final e in (j as List?) ?? const [])
        (DateTime.parse((e as List)[0] as String).toLocal(), DateTime.parse(e[1] as String).toLocal()),
    ];

class SessionRecord {
  SessionRecord({
    required this.taskId,
    required this.start,
    required this.end,
    required this.creditedMinutes,
    required this.seeds,
    this.restMinutes = 0,
    this.pet,
    this.breaks = const [],
  });

  final String taskId;
  final DateTime start;
  final DateTime end;
  final int creditedMinutes;
  final int seeds;

  /// 기록 중 '쉬기'로 쉰 시간(분). 기록 시간에서 빠진다.
  final int restMinutes;

  /// 이 기록의 햇살을 받은 펫(종 이름). 예전 기록에는 없다.
  final String? pet;

  /// 하루 시계에 빈칸으로 남길 만큼 길게 쉰 구간들(5분 이상).
  final List<(DateTime, DateTime)> breaks;

  /// 이 기록이 들어가는 하루(끝난 시각 기준). 기록이 많아지면 자주 세므로 한 번만 셈한다.
  late final String day = logicalDayKey(end);

  int get rawMinutes => end.difference(start).inMinutes;

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'creditedMinutes': creditedMinutes,
        'seeds': seeds,
        if (restMinutes > 0) 'rest': restMinutes,
        if (pet != null) 'pet': pet,
        if (breaks.isNotEmpty) 'breaks': _breaksToJson(breaks),
      };

  factory SessionRecord.fromJson(Map<String, dynamic> j) => SessionRecord(
        taskId: j['taskId'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        creditedMinutes: j['creditedMinutes'] as int,
        seeds: j['seeds'] as int,
        restMinutes: (j['rest'] as int?) ?? 0,
        pet: j['pet'] as String?,
        breaks: _breaksFromJson(j['breaks']),
      );
}

class ActiveSession {
  ActiveSession({
    required this.taskId,
    required this.start,
    this.pomodoro = false,
    this.pausedSeconds = 0,
    this.breakStart,
    this.pomoDone = 0,
    this.askAfterMinutes = defaultAskAfter,
    this.touched,
    List<(DateTime, DateTime)>? breaks,
  }) : breaks = breaks ?? [];

  /// 이만큼(집중 분) 지나면 아직 하고 있는지 묻는다.
  static const defaultAskAfter = 180;

  final String taskId;

  /// 시작 시각을 저장하므로 앱을 꺼도 경과 시간이 정확하다.
  final DateTime start;

  /// 뽀모도로(25분 집중·5분 쉬기)를 켰는지.
  bool pomodoro;

  /// 지금까지 쉰 시간(초). 기록 시간에서 뺀다.
  int pausedSeconds;

  /// 쉬는 중이면 쉬기 시작한 시각.
  DateTime? breakStart;

  /// 끝낸 집중 묶음 수.
  int pomoDone;

  /// 집중 시간이 이만큼(분) 되면 아직 하고 있는지 묻는다. '계속 하는 중'을 누르면 뒤로 미룬다.
  int askAfterMinutes;

  /// 쉬기·이어서·'계속 하는 중'을 마지막으로 누른 때. 켜 둔 채 잊었는지 가른다.
  DateTime? touched;

  /// 끝난 쉬는 구간들.
  final List<(DateTime, DateTime)> breaks;

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        // 기록 중에 시간대가 바뀌어도(해외 이동·서머타임) 지난 시간이 틀리지 않게 세계 표준시로 적는다.
        'start': start.toUtc().toIso8601String(),
        if (pomodoro) 'pomo': true,
        if (pausedSeconds > 0) 'paused': pausedSeconds,
        if (breakStart != null) 'breakAt': breakStart!.toUtc().toIso8601String(),
        if (pomoDone > 0) 'pomoDone': pomoDone,
        if (askAfterMinutes != defaultAskAfter) 'askAt': askAfterMinutes,
        if (touched != null) 'touched': touched!.toUtc().toIso8601String(),
        if (breaks.isNotEmpty) 'breaks': _breaksToJson([for (final (s, e) in breaks) (s.toUtc(), e.toUtc())]),
      };

  factory ActiveSession.fromJson(Map<String, dynamic> j) => ActiveSession(
        taskId: j['taskId'] as String,
        start: DateTime.parse(j['start'] as String).toLocal(),
        pomodoro: (j['pomo'] as bool?) ?? false,
        pausedSeconds: (j['paused'] as int?) ?? 0,
        breakStart: j['breakAt'] == null ? null : DateTime.parse(j['breakAt'] as String).toLocal(),
        pomoDone: (j['pomoDone'] as int?) ?? 0,
        askAfterMinutes: (j['askAt'] as int?) ?? defaultAskAfter,
        touched: j['touched'] == null ? null : DateTime.parse(j['touched'] as String).toLocal(),
        breaks: _breaksFromJson(j['breaks']),
      );
}

/// 하루가 바뀌는 시각. 새벽 4시 전 기록은 전날로 친다(밤샘 공부를 끊지 않으려고).
const dayStartHour = 4;

/// 달력에서 [n]일 뒤(음수면 앞)의 같은 시각. 하루를 24시간으로 더하면 서머타임이 있는 나라에서
/// 봄·가을 하루씩 날짜를 건너뛰거나 겹치므로, 날짜 계산은 꼭 이 함수로 한다.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n, d.hour, d.minute, d.second);

/// 달력으로 며칠 차이인가([to] - [from], 시각은 무시).
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// [day] 자정부터 센 시계 시각(시간 단위). 다음 날 새벽 2시는 26.
double clockHoursFrom(DateTime day, DateTime t) =>
    daysBetween(day, t) * 24 + t.hour + t.minute / 60 + t.second / 3600;

/// 어떤 순간이 속한 '하루'(yyyy-MM-dd). 새벽 4시 전이면 전날.
String logicalDayKey(DateTime t) => dayKey(t.hour < dayStartHour ? DateTime(t.year, t.month, t.day - 1) : t);

/// 하루 [day]가 시작하는 순간(그날 새벽 4시).
DateTime dayStartOf(String day) {
  final d = DateTime.parse(day);
  return DateTime(d.year, d.month, d.day, dayStartHour);
}

/// 달력 날짜(자정 기준)를 yyyy-MM-dd로.
String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
