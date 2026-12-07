enum TaskCategory {
  study('학습', '📚'),
  exercise('운동', '🏃'),
  hobby('취미', '🎨'),
  life('생활', '🧺');

  const TaskCategory(this.label, this.icon);
  final String label;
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
  });

  final String id;
  String title;
  TaskCategory category;
  int targetMinutes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'targetMinutes': targetMinutes,
      };

  factory TaskItem.fromJson(Map<String, dynamic> j) => TaskItem(
        id: j['id'] as String,
        title: j['title'] as String,
        category: TaskCategory.fromName(j['category'] as String),
        targetMinutes: j['targetMinutes'] as int,
      );
}

class SessionRecord {
  SessionRecord({
    required this.taskId,
    required this.start,
    required this.end,
    required this.creditedMinutes,
    required this.seeds,
  });

  final String taskId;
  final DateTime start;
  final DateTime end;
  final int creditedMinutes;
  final int seeds;

  int get rawMinutes => end.difference(start).inMinutes;

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'creditedMinutes': creditedMinutes,
        'seeds': seeds,
      };

  factory SessionRecord.fromJson(Map<String, dynamic> j) => SessionRecord(
        taskId: j['taskId'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        creditedMinutes: j['creditedMinutes'] as int,
        seeds: j['seeds'] as int,
      );
}

class ActiveSession {
  ActiveSession({required this.taskId, required this.start});
  final String taskId;

  /// 시작 시각을 저장하므로 앱을 꺼도 경과 시간이 정확하다.
  final DateTime start;

  Map<String, dynamic> toJson() =>
      {'taskId': taskId, 'start': start.toIso8601String()};

  factory ActiveSession.fromJson(Map<String, dynamic> j) => ActiveSession(
        taskId: j['taskId'] as String,
        start: DateTime.parse(j['start'] as String),
      );
}

String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
