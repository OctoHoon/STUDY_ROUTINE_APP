import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/analytics.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';

class _Sink extends AnalyticsSink {
  final got = <AnalyticsEvent>[];
  final errs = <Object>[];
  @override
  void send(AnalyticsEvent e) => got.add(e);
  @override
  void sendError(Object error, StackTrace? stack, {required bool fatal}) => errs.add(error);
}

void main() {
  late DateTime now;
  late AppController c;
  late _Sink sink;

  setUp(() async {
    Analytics.recent.clear();
    Analytics.errors.clear();
    Analytics.sinks.clear();
    sink = _Sink();
    Analytics.sinks.add(sink);
    now = DateTime(2026, 12, 7, 9);
    Analytics.clock = () => now;
    c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '비밀 다짐', species: Species.sprout, petName: '비밀이');
  });

  tearDown(() => Analytics.sinks.clear());

  test('기록 시작·끝·마감이 사건으로 남고 보낼 곳에도 간다', () async {
    final t = c.state.tasks.first;
    await c.start(t.id);
    now = now.add(const Duration(minutes: 12));
    await c.pauseActive();
    now = now.add(const Duration(minutes: 3));
    await c.resumeActive();
    now = now.add(const Duration(minutes: 8));
    await c.stop();
    await c.closeDay(note: '오늘 일기');
    final names = Analytics.recent.map((e) => e.name).toList();
    expect(names, containsAllInOrder(['app_open', 'onboarding_done', 'record_start', 'break_start', 'record_stop', 'day_close']));
    final stop = Analytics.recent.firstWhere((e) => e.name == 'record_stop');
    expect(stop.params['min'], 20);
    expect(stop.params['rest'], 3);
    expect(stop.params['cat'], 'study');
    expect(sink.got.length, Analytics.recent.length);
  });

  test('사용자가 쓴 글(할 일 이름·다짐·펫 이름·일기)은 사건에 들어가지 않는다', () async {
    final t = c.state.tasks.first;
    await c.start(t.id);
    now = now.add(const Duration(minutes: 6));
    await c.stop();
    await c.closeDay(note: '오늘 일기');
    final all = Analytics.recent.map((e) => e.params.values.join(' ')).join(' ');
    for (final secret in ['비밀 다짐', '비밀이', '오늘 일기', t.title]) {
      expect(all.contains(secret), isFalse, reason: secret);
    }
  });

  test('오류는 한 줄로 남고 보낼 곳에도 간다, 오래된 건 잘린다', () {
    for (var i = 0; i < Analytics.keepErrors + 5; i++) {
      Analytics.error(StateError('깨짐 $i'), StackTrace.current, where: 'test');
    }
    expect(Analytics.errors.length, Analytics.keepErrors);
    expect(Analytics.errors.last, contains('깨짐 ${Analytics.keepErrors + 4}'));
    expect(sink.errs.length, Analytics.keepErrors + 5);
    expect(Analytics.recent.last.name, 'app_error');
  });

  test('사건은 최근 것만 남는다', () {
    for (var i = 0; i < Analytics.keep + 20; i++) {
      Analytics.log('x', {'i': i});
    }
    expect(Analytics.recent.length, Analytics.keep);
    expect(Analytics.recent.last.params['i'], Analytics.keep + 19);
  });
}
