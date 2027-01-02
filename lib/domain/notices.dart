import '../l10n/tr.dart';
import '../data/app_controller.dart';
import 'models.dart';

/// 예약할 휴대폰 알림 하나(12-29). 언제·무슨 글로 띄울지만 정하고, 거는 일은 ui/reminder.dart 가 한다.
class Notice {
  const Notice(this.id, this.at, this.title, this.body, {this.recording = false});
  final int id;
  final DateTime at;
  final String title, body;

  /// 기록 중 알림(목표 채움·3시간)인가. 아니면 저녁 마감 알림.
  final bool recording;

  /// 같은 예약인지 견줄 때 쓴다.
  /// 시간대가 바뀌면 같은 '21:30'이라도 다른 순간이라 세계 표준시로 적는다.
  String get key => '$id|${at.toUtc().toIso8601String()}|$title|$body';
}

const goalNoticeId = 200, stillNoticeId = 201;

/// 저녁 마감 알림을 거는 날(오늘부터 며칠 뒤). 앱을 열 때마다 다시 거니,
/// 오래 안 들어오면 저절로 뜸해지다가 한 달 뒤엔 멈춘다(귀찮게 하지 않으려고).
const closeNoticeDays = [0, 1, 2, 3, 4, 5, 6, 9, 13, 20, 29];

/// 지금 상태에서 걸어 둘 알림 전부.
List<Notice> planNotices(AppController c, {bool recordingOn = true}) {
  return [..._closeNotices(c), if (recordingOn) ..._recordingNotices(c)];
}

List<Notice> _closeNotices(AppController c) {
  final st = c.state;
  if (!st.onboarded || !st.reminderOn) return const [];
  final now = c.clock();
  final name = (st.petName ?? '').trim().isEmpty ? tr('펫') : st.petName!.trim();
  final out = <Notice>[];
  for (final i in closeNoticeDays) {
    final at = DateTime(now.year, now.month, now.day + i, st.reminderMinutes ~/ 60, st.reminderMinutes % 60);
    if (!at.isAfter(now)) continue;
    // 새벽 4시 전에 맞춘 알림은 전날 하루의 마감이다.
    final day = logicalDayKey(at);
    if (st.stamps.contains(day) || st.vacations.contains(day)) continue; // 이미 마감했거나 쉬는 날
    if (st.tasks.isNotEmpty && c.tasksOn(day).isEmpty && c.creditedOn(day) == 0) continue; // 할 일이 없는 요일
    final did = day == c.todayKey ? c.creditedToday : 0;
    out.add(Notice(
      100 + i,
      at,
      i < 3 ? tr('오늘 하루 어땠어?') : tr('언제 와도 반가워!'),
      did > 0
          ? tr('오늘 {p0} 했네! 한 줄 남기고 도장 쾅 찍자.', {'p0': fmtHm(did)})
          : i < 3
              ? tr('{p0|이} 기다려요. 한 줄 남기고 도장 쾅 찍어요!', {'p0': name})
              : tr('{p0|이} 5분만 같이 하고 싶대요.', {'p0': name}),
    ));
  }
  return out;
}

List<Notice> _recordingNotices(AppController c) {
  final a = c.state.active;
  if (a == null || a.breakStart != null) return const []; // 쉬는 중엔 울리지 않는다
  final now = c.clock();
  final done = c.activeElapsed;
  final task = c.taskById(a.taskId);
  final title = task?.title ?? tr('기록');
  final out = <Notice>[];
  if (task != null && task.targetMinutes > 0) {
    final need = Duration(minutes: task.targetMinutes - c.taskCreditedToday(task.id));
    if (need > done) {
      out.add(Notice(goalNoticeId, _sec(now.add(need - done)), tr('{p0} 목표를 채웠어!', {'p0': title}),
          tr('여기까지 해도 좋고, 더 해도 좋아.'), recording: true));
    }
  }
  // '계속 하는 중'을 누르면 묻는 때가 뒤로 밀리고, 알림도 따라간다.
  final check = Duration(minutes: a.askAfterMinutes);
  if (check > done) {
    out.add(Notice(stillNoticeId, _sec(now.add(check - done)), tr('아직 {p0} 하고 있어?', {'p0': title}),
        tr('{p0}시간째 기록 중이야. 끝났다면 앱에서 멈춰 줘.', {'p0': a.askAfterMinutes ~/ 60}), recording: true));
  }
  return out;
}

/// 초 아래는 버린다(같은 기록이면 언제 셈해도 같은 시각이 나오게 5초 단위로).
DateTime _sec(DateTime t) => DateTime.fromMillisecondsSinceEpoch((t.millisecondsSinceEpoch / 5000).round() * 5000);
