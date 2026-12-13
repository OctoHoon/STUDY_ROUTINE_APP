import 'dart:convert';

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
  })  : tasks = tasks ?? [],
        sessions = sessions ?? [],
        stamps = stamps ?? {},
        vacations = vacations ?? {},
        feedbackDays = feedbackDays ?? {},
        notes = notes ?? {};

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
      });

  factory AppState.fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        ((j[k] as List?) ?? []).map((e) => f(e as Map<String, dynamic>)).toList();
    Set<String> set(String k) => ((j[k] as List?) ?? []).cast<String>().toSet();
    return AppState(
      goal: j['goal'] as String?,
      species: j['species'] == null ? null : Species.fromName(j['species'] as String),
      petName: j['petName'] as String?,
      seeds: (j['seeds'] as int?) ?? 0,
      sunshine: (j['sunshine'] as int?) ?? 0,
      branch: j['branch'] == null ? null : TaskCategory.fromName(j['branch'] as String),
      tasks: list('tasks', TaskItem.fromJson),
      sessions: list('sessions', SessionRecord.fromJson),
      active: j['active'] == null
          ? null
          : ActiveSession.fromJson(j['active'] as Map<String, dynamic>),
      stamps: set('stamps'),
      vacations: set('vacations'),
      feedbackDays: set('feedbackDays'),
      notes: ((j['notes'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as String)),
    );
  }
}
