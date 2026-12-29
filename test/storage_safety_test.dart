import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/load_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _main = 'app_state_v1', _c1 = 'app_state_copy1', _c2 = 'app_state_copy2', _broken = 'app_state_broken';

Future<String> _sample({int seeds = 0}) async {
  var now = DateTime(2026, 12, 7, 9);
  final m = MemoryStorage();
  final c = AppController(storage: m, clock: () => now);
  await c.load();
  await c.onboard(goal: '합격하기', species: Species.cat, petName: '나비');
  for (var i = 0; i < 3; i++) {
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
  }
  c.state.seeds += seeds;
  return c.state.toJsonString();
}

class _FailingStorage extends MemoryStorage {
  bool fail = false;
  @override
  Future<void> save(AppState state) async => fail ? throw StateError('자리 없음') : super.save(state);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('처음 쓰는 기기는 새로 시작하고 아무 알림도 없다', () async {
    SharedPreferences.setMockInitialValues({});
    final s = PrefsStorage();
    expect((await s.load()).onboarded, isFalse);
    expect(s.outcome, LoadOutcome.ok);
  });

  test('쓰다 만 저장본은 자동 사본으로 되살리고 원본을 남긴다', () async {
    final good = await _sample();
    SharedPreferences.setMockInitialValues({_main: good.substring(0, good.length ~/ 2), _c1: good});
    final s = PrefsStorage();
    final st = await s.load();
    expect(s.outcome, LoadOutcome.fromCopy);
    expect(st.petName, '나비');
    expect(st.sessions, hasLength(3));
    final p = await SharedPreferences.getInstance();
    expect(p.getString(_broken), good.substring(0, good.length ~/ 2));
  });

  test('첫째 사본도 깨졌으면 둘째 사본을 쓴다. 다 깨졌으면 새로 시작하되 원본을 남긴다', () async {
    final good = await _sample();
    SharedPreferences.setMockInitialValues({_main: '{', _c1: '???', _c2: good});
    var s = PrefsStorage();
    expect((await s.load()).petName, '나비');
    expect(s.outcome, LoadOutcome.fromCopy);

    SharedPreferences.setMockInitialValues({_main: '{', _c1: '???'});
    s = PrefsStorage();
    expect((await s.load()).onboarded, isFalse);
    expect(s.outcome, LoadOutcome.lost);
    expect((await SharedPreferences.getInstance()).getString(_broken), '{');
  });

  test('기록 한 줄이 깨져도 나머지는 모두 불러온다', () async {
    final j = jsonDecode(await _sample()) as Map<String, dynamic>;
    (j['sessions'] as List)[1] = {'taskId': 'x', 'start': '어제쯤'};
    (j['tasks'] as List).add('엉뚱한 줄');
    (j['house4'] as List).add({'id': 3});
    j['active'] = {'taskId': 'x'};
    SharedPreferences.setMockInitialValues({_main: jsonEncode(j)});
    final s = PrefsStorage();
    final st = await s.load();
    expect(s.outcome, LoadOutcome.trimmed);
    expect(st.sessions, hasLength(2));
    expect(st.tasks, hasLength(2));
    expect(st.active, isNull);
    expect(st.dropped, 4);
    // 깨진 채로는 사본을 만들지 않는다(멀쩡한 어제 사본을 덮지 않게).
    expect((await SharedPreferences.getInstance()).getString(_c1), isNull);
  });

  test('사본은 하루에 한 번, 어제 것은 둘째 칸으로 간다', () async {
    final a = await _sample(), b = await _sample(seeds: 5), d = await _sample(seeds: 9);
    SharedPreferences.setMockInitialValues({_main: a});
    final p = await SharedPreferences.getInstance();
    await PrefsStorage(clock: () => DateTime(2026, 12, 7, 9)).load();
    expect(p.getString(_c1), a);
    await p.setString(_main, b);
    await PrefsStorage(clock: () => DateTime(2026, 12, 7, 20)).load();
    expect(p.getString(_c1), a);
    await p.setString(_main, d);
    await PrefsStorage(clock: () => DateTime(2026, 12, 8, 9)).load();
    expect(p.getString(_c1), d);
    expect(p.getString(_c2), a);
  });

  test('겹쳐 저장해도 마지막 상태가 남는다', () async {
    SharedPreferences.setMockInitialValues({});
    final s = PrefsStorage();
    final st = AppState.fromJsonString(await _sample());
    final waits = <Future<void>>[];
    for (var i = 1; i <= 20; i++) {
      st.seeds = i;
      waits.add(s.save(st));
    }
    await Future.wait(waits);
    expect((await PrefsStorage().load()).seeds, 20);
  });

  test('저장을 못 하면 앱은 멈추지 않고 알리며, 다시 되면 풀린다', () async {
    final m = _FailingStorage();
    final c = AppController(storage: m, clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'g', species: Species.cat, petName: '나비');
    m.fail = true;
    await c.updateGoal('새 다짐');
    expect(c.saveFailed, isTrue);
    expect(c.state.goal, '새 다짐');
    m.fail = false;
    await c.setSound(false);
    expect(c.saveFailed, isFalse);
  });

  test('백업: 예전 저장본도 지금 모양으로 옮기고, 시험용 탭은 따라오지 않으며, 되돌릴 수 있다', () async {
    final j = jsonDecode(await _sample()) as Map<String, dynamic>;
    // 12-18 이전 저장본처럼 옮긴 표시를 지우고 예전 키로 둔다.
    (j['owned'] as List).removeWhere((k) => {'tile24', 'wall4', 'turn4b', 'hooks1220', 'front1227', 'remodelInit'}.contains(k));
    j['house3'] = j.remove('house4');
    j['test'] = true;
    final backup = jsonEncode({'app': 'haru_sprout', 'v': 1, 'state': j});

    final m = MemoryStorage();
    final c = AppController(storage: m, clock: () => DateTime(2026, 12, 8, 9));
    await c.load();
    await c.onboard(goal: '지금 다짐', species: Species.rabbit, petName: '토토');
    await c.restoreBackup(c.readBackup(backup)!);
    expect(c.state.petName, '나비');
    expect(c.state.testMode, isFalse);
    expect(c.state.owned, containsAll(['tile24', 'wall4', 'turn4b', 'hooks1220', 'front1227', 'remodelInit']));
    expect(c.state.owned, isNot(contains('widenOld')));
    // 옮긴 뒤 다시 켠 것과 모습이 같다.
    final after = c.state.toJsonString();
    final again = AppController(storage: MemoryStorage()..saved = AppState.fromJsonString(after), clock: () => DateTime(2026, 12, 8, 9));
    await again.load();
    expect(again.state.toJsonString(), after);

    expect(await c.undoRestore(), isTrue);
    expect(c.state.petName, '토토');
    expect(await c.undoRestore(), isFalse);
  });

  test('펫이 없는 빈 백업은 받지 않는다', () {
    final c = AppController(storage: MemoryStorage());
    expect(c.readBackup('{"app":"haru_sprout","state":{}}'), isNull);
  });

  testWidgets('깨진 저장본을 살렸으면 켰을 때 한 번 알린다', (t) async {
    final good = await _sample();
    SharedPreferences.setMockInitialValues({_main: '{', _c1: good});
    final c = AppController(storage: PrefsStorage(), clock: () => DateTime(2026, 12, 7, 12));
    await c.load();
    await t.pumpWidget(MaterialApp(home: StorageNotice(controller: c, child: const Scaffold())));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('저장된 기록이 일부 깨져 있었어요'), findsOneWidget);
    await t.tap(find.text('확인'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.loadOutcome, LoadOutcome.ok);
    // 저장을 못 하면 위에 띠가 뜬다.
    c.saveFailed = true;
    c.clearLoadOutcome();
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    c.notifyListeners();
    await t.pump();
    expect(find.byKey(const Key('saveFailed')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
