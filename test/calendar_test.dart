// 날짜 계산. 서머타임이 있는 곳에서도 맞는지 TZ=America/New_York 으로도 돌린다(.github/workflows/test.yml).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/models.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  test('1년 내내 하루씩 정확히 넘어간다', () {
    var d = DateTime(2027, 1, 1);
    for (var i = 1; i <= 365; i++) {
      final n = addDays(d, 1);
      expect(daysBetween(d, n), 1, reason: '$d');
      expect(daysBetween(DateTime(2027, 1, 1), n), i);
      expect(addDays(n, -1), d);
      d = n;
    }
    expect(dayKey(d), '2028-01-01');
  });

  test('하루의 경계는 어느 날이든 새벽 4시다', () {
    for (var i = 0; i < 365; i++) {
      final d = addDays(DateTime(2027, 1, 1), i);
      final k = dayKey(d);
      expect(dayStartOf(k).hour, 4);
      expect(logicalDayKey(DateTime(d.year, d.month, d.day, 4)), k);
      expect(logicalDayKey(DateTime(d.year, d.month, d.day, 23, 59)), k);
      expect(logicalDayKey(DateTime(d.year, d.month, d.day, 3, 59)), dayKey(addDays(d, -1)));
    }
  });

  test('시계 시각은 서머타임 날에도 벽시계 그대로다', () {
    for (final day in [DateTime(2027, 3, 14), DateTime(2027, 11, 7), DateTime(2027, 6, 1)]) {
      expect(clockHoursFrom(day, DateTime(day.year, day.month, day.day, 13, 30)), 13.5);
      expect(clockHoursFrom(day, DateTime(day.year, day.month, day.day + 1, 2)), 26);
    }
  });

  test('연속 출석은 봄·가을 시간이 바뀌는 날에도 끊기거나 줄지 않는다', () async {
    for (final end in [DateTime(2027, 3, 20, 10), DateTime(2027, 11, 12, 10)]) {
      final c = AppController(storage: MemoryStorage(), clock: () => end);
      await c.load();
      await c.onboard(goal: 'g', species: Species.cat, petName: '나비');
      c.state.stamps.addAll([for (var i = 1; i <= 15; i++) dayKey(addDays(end, -i))]);
      expect(c.streak, 15);
      expect(c.daysSinceLastRecord, 1);
    }
  });

  test('기록 중 시작 시각은 시간대와 상관없는 순간으로 저장한다', () {
    final start = DateTime(2026, 12, 7, 22, 15, 30);
    final a = ActiveSession(taskId: 't', start: start, breakStart: start.add(const Duration(minutes: 9)));
    final j = a.toJson();
    expect(j['start'], endsWith('Z'));
    final b = ActiveSession.fromJson(j);
    expect(b.start, start);
    expect(b.start.isUtc, isFalse);
    expect(b.breakStart, a.breakStart);
    // 예전 저장본(시간대 표시 없음)도 그대로 읽는다.
    expect(ActiveSession.fromJson({'taskId': 't', 'start': '2026-12-07T22:15:30.000'}).start, start);
  });

  test('시험 환경의 시간대', () {
    final tz = Platform.environment['TZ'];
    if (tz != 'America/New_York') return;
    expect(DateTime(2027, 3, 15).difference(DateTime(2027, 3, 14)).inHours, 23, reason: 'TZ가 적용되지 않았다');
  });
}
