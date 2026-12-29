import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/notices.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  late DateTime now;
  late AppController c;
  setUp(() async {
    now = DateTime(2026, 12, 7, 10); // 월요일
    c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
  });
  Future<void> begin() => c.onboard(goal: '합격', species: Species.sprout, petName: '콩이');
  List<Notice> close() => planNotices(c).where((n) => !n.recording).toList();
  List<Notice> rec() => planNotices(c).where((n) => n.recording).toList();

  test('시작하기 전에는 아무 알림도 걸지 않는다', () {
    expect(planNotices(c), isEmpty);
  });

  test('저녁 알림: 첫 한 주는 매일, 그 뒤엔 뜸하게, 한 달 안에서 끝난다', () async {
    await begin();
    final l = close();
    expect(l.length, closeNoticeDays.length);
    expect(l.first.at, DateTime(2026, 12, 7, 21, 30));
    expect(l.last.at.difference(now).inDays, lessThan(31));
    expect(l.map((n) => n.id).toSet().length, l.length);
    expect(l.first.body, contains('콩이가'));
  });

  test('오늘 마감했으면 오늘은 울리지 않는다', () async {
    await begin();
    c.state.stamps.add('2026-12-07');
    expect(close().first.at, DateTime(2026, 12, 8, 21, 30));
  });

  test('휴가와 할 일 없는 요일은 건너뛴다', () async {
    await begin();
    c.state.vacations.add('2026-12-08');
    for (final t in c.state.tasks) {
      t.days = 127 & ~(1 << 2); // 수요일(9일)만 쉼
    }
    final days = close().map((n) => n.at.day).toList();
    expect(days, isNot(contains(8)));
    expect(days, isNot(contains(9)));
    expect(days, containsAll([7, 10]));
  });

  test('새벽 알림은 전날 하루의 마감으로 본다', () async {
    await begin();
    await c.setReminder(minutes: 60); // 새벽 1시
    c.state.stamps.add('2026-12-07');
    expect(close().first.at, DateTime(2026, 12, 9, 1));
  });

  test('끄면 걸지 않는다', () async {
    await begin();
    await c.setReminder(on: false);
    expect(close(), isEmpty);
  });

  test('기록 중: 목표를 채울 순간과 3시간 되는 순간', () async {
    await begin();
    final t = c.state.tasks.first..targetMinutes = 90;
    await c.start(t.id);
    now = now.add(const Duration(minutes: 30));
    final l = rec();
    expect(l.map((n) => n.id), [goalNoticeId, stillNoticeId]);
    expect(l[0].at, DateTime(2026, 12, 7, 11, 30));
    expect(l[1].at, DateTime(2026, 12, 7, 13));
    // 시간이 흘러도 예약 시각은 그대로라 다시 걸지 않는다.
    now = now.add(const Duration(minutes: 7, seconds: 3));
    expect(rec().map((n) => n.key), l.map((n) => n.key));
    expect(planNotices(c, recordingOn: false).any((n) => n.recording), isFalse);
  });

  test("'계속 하는 중'을 누르면 다음 확인 알림이 3시간 뒤로 밀린다", () async {
    await begin();
    await c.start((c.state.tasks.first..targetMinutes = 60).id);
    now = now.add(const Duration(hours: 3, minutes: 10));
    expect(rec(), isEmpty);
    await c.keepGoing();
    expect(rec().single.id, stillNoticeId);
    expect(rec().single.at, now.add(const Duration(hours: 3)));
  });

  test('쉬는 중엔 기록 알림이 없고, 이어 하면 쉰 만큼 밀린다', () async {
    await begin();
    await c.start((c.state.tasks.first..targetMinutes = 60).id);
    now = now.add(const Duration(minutes: 20));
    await c.pauseActive();
    expect(rec(), isEmpty);
    now = now.add(const Duration(minutes: 15));
    await c.resumeActive();
    expect(rec().first.at, DateTime(2026, 12, 7, 11, 15));
  });
}
