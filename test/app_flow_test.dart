import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/app_state.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 홈 '오늘' 목록에서 화면 밖에 있으면 보일 때까지 내린다.
Future<void> reveal(WidgetTester tester, Finder f) async {
  if (f.hitTestable().evaluate().isNotEmpty) return;
  final list = find.descendant(of: find.byKey(const Key('todayPage')), matching: find.byType(Scrollable)).first;
  await tester.dragUntilVisible(f, list, const Offset(0, -150));
  await tester.pump();
}

void main() {
  testWidgets('첫 실행부터 기록·보상까지 한 바퀴', (tester) async {
    await initializeDateFormatting('ko');
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(HaruApp(controller: c));
    await tester.enterText(find.byKey(const Key('goalField')), '임용고시 합격');
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboardNext')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('taskIdea-0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('startButton')));
    await tester.pump();
    expect(find.byKey(const Key('mottoFrame-h6-motto')), findsOneWidget); // 거실 벽 다짐 액자
    // 처음엔 새싹이 안내가 뜬다: 몇 장 넘겨 보고 건너뛴다.
    // 펫이 집에 걸어 들어오는 장면이 먼저 나온 뒤에 뜬다.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('tutorialCard')), findsNothing);
    await tester.pump(const Duration(milliseconds: 4000));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('tutorialCard')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorialNext')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('tutorialSkip')));
    await tester.pump();
    expect(find.byKey(const Key('tutorialCard')), findsNothing);
    expect(c.state.tutorialDone, isTrue);

    await reveal(tester, find.text('편집'));
    await tester.tap(find.text('편집'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final firstTask = c.state.tasks.first.id;
    await tester.tap(find.byKey(Key('play-$firstTask')));
    await tester.pump();
    expect(find.byKey(const Key('clockLabel')), findsOneWidget);
    // 5분이 안 되면 끝낼 수 없다(취소만).
    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<FilledButton>(find.byKey(const Key('stopButton'))).onPressed, isNull);
    expect(find.byKey(const Key('minNote')), findsOneWidget);

    now = now.add(const Duration(minutes: 22));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('stopButton')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('수고했어요!'), findsOneWidget);
    expect(c.state.seeds, 25); // 출석 도장 씨앗은 하루 마감 때
    await tester.tap(find.byKey(const Key('rewardOk')));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('홈의 할 일 칩으로 바로 기록을 시작하고, 끝내면 하루 시계가 찬다', (tester) async {
    await initializeDateFormatting('ko');
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.cat, petName: '구름이');
    await c.setTutorialDone(true);
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(HaruApp(controller: c));
    final t = c.state.tasks.first;
    await reveal(tester, find.byKey(Key('taskChip-${t.id}')));
    await tester.tap(find.byKey(Key('taskChip-${t.id}')));
    await tester.pump();
    expect(c.state.active?.taskId, t.id);
    expect(find.byKey(const Key('clockLabel')), findsOneWidget);

    // 기록 중에도 다른 탭으로 갈 수 있고, 아래 막대를 누르면 기록 화면으로 돌아온다.
    await tester.tap(find.text('앨범'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('stopButton')), findsNothing);
    expect(find.byKey(const Key('activeBar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('activeBar')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('activeBar')), findsNothing);

    now = now.add(const Duration(minutes: 30));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('stopButton')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('rewardOk')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.todaySegments().single.$2, 30);
    expect(find.text('30분'), findsOneWidget); // 하루 시계 가운데
  });

  testWidgets('기록 달력: 도장 찍힌 날을 누르면 그날 기록이 보이고 한 줄 일기를 남긴다', (tester) async {
    await initializeDateFormatting('ko');
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.rabbit, petName: '모찌');
    await c.setTutorialDone(true);
    final t = c.state.tasks.first;
    await c.start(t.id);
    now = now.add(const Duration(minutes: 40));
    await c.stop();
    await c.closeDay();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(HaruApp(controller: c));
    await tester.tap(find.byKey(const Key('page-1')));
    for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    expect(c.state.stamps, contains('2026-12-07'));
    await tester.ensureVisible(find.byKey(const Key('day-2026-12-07')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('day-2026-12-07')));
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(t.title), findsWidgets);
    expect(find.text('40분'), findsWidgets);
    await tester.enterText(find.byKey(const Key('noteField')), '  단어 100개 외움  ');
    await tester.tap(find.byKey(const Key('saveNote')));
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(c.noteOn('2026-12-07'), '단어 100개 외움');
    expect(find.byIcon(Icons.edit_note), findsOneWidget);
    // 저장 형식 호환: 다시 읽어도 일기가 남는다.
    final again = AppState.fromJsonString(c.state.toJsonString());
    expect(again.notes['2026-12-07'], '단어 100개 외움');
  });

  testWidgets('낮에 목표 전 마감은 한 번 묻는다', (tester) async {
    var now = DateTime(2026, 12, 7, 10);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.cat, petName: '구름');
    await c.setTutorialDone(true);
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 10));
    await c.stop();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await reveal(tester, find.text('하루 마감'));
    await tester.tap(find.text('하루 마감'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('earlyCloseDialog')), findsOneWidget);
    await tester.tap(find.text('나중에'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('closeAsk')), findsNothing);
    await tester.tap(find.text('하루 마감'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('earlyCloseOk')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('closeAsk')), findsOneWidget);
  });

  testWidgets('하루 마감: 캐릭터가 묻고, 한 줄 일기를 남기면 도장 쾅과 연속 출석', (tester) async {
    var now = DateTime(2026, 12, 7, 21);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.cat, petName: '구름');
    await c.setTutorialDone(true);
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(HaruApp(controller: c));
    await reveal(tester, find.text('하루 마감'));
    await tester.tap(find.text('하루 마감'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('closeAsk')), findsOneWidget);
    expect(_plain('남았지만'), findsOneWidget); // 모자라도 칭찬
    await tester.enterText(find.byKey(const Key('closeNote')), '조금이라도 했다');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.byKey(const Key('stampButton')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('stampButton')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('streakCard')), findsOneWidget);
    expect(find.text('연속 출석 1일째'), findsOneWidget);
    expect(c.state.stamps, {'2026-12-07'});
    expect(c.noteOn('2026-12-07'), '조금이라도 했다');
    await tester.tap(find.text('좋아!'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    // 마감 선물: 열매를 톡 → 쪼개지고 한 줄이 나온다.
    expect(find.byKey(const Key('fortuneFruit')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fortuneFruit')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('fortuneText')), findsOneWidget);
    expect(c.fortuneOn('2026-12-07'), isNotNull);
    await tester.tap(find.byKey(const Key('fortuneKeep')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.byKey(const Key('fortuneText')), findsNothing);
  });

  testWidgets('집에서 편집으로 들어가 할 일을 추가하면 바로 목록에 보인다', (tester) async {
    var now = DateTime(2026, 12, 7, 9);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '매일 한 걸음', species: Species.cat, petName: '구름이');
    await c.setTutorialDone(true);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HaruApp(controller: c));
    await reveal(tester, find.text('편집'));
    await tester.tap(find.text('편집'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('addTask')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800)); // 아래에서 올라오는 시트가 다 올라올 때까지
    await tester.enterText(find.byKey(const Key('taskTitle')), '기타 연습');
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveTask')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('기타 연습'), findsOneWidget);
    // 카드를 눌러 이름을 고친다.
    final id = c.state.tasks.last.id;
    // 오른쪽 아래 '할 일 추가' 버튼에 가리지 않게 카드 왼쪽 위를 누른다.
    await tester.tapAt(tester.getTopLeft(find.byKey(Key('edit-$id'))) + const Offset(30, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.enterText(find.byKey(const Key('taskTitle')), '우쿨렐레 연습');
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveTask')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('우쿨렐레 연습'), findsOneWidget);
    expect(c.taskById(id)!.title, '우쿨렐레 연습');
  });
}

/// 낱말 붙임 기호(U+2060)를 빼고 글자를 찾는다.
Finder _plain(String t) => find.byWidgetPredicate((w) => w is Text && (w.data ?? '').replaceAll('\u2060', '').contains(t));
