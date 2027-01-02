// 펫·간식·진화·앨범 창이 작은 폰·큰 글씨·영어에서도 넘치지 않고, 닫는 단추를 누를 수 있는지 본다(1-2 점검).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/events.dart';
import 'package:haru_sprout/domain/fortunes.dart';
import 'package:haru_sprout/domain/snacks.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/l10n/tr.dart';
import 'package:haru_sprout/ui/app.dart';
import 'package:haru_sprout/ui/screens/decorate_screen.dart';
import 'package:haru_sprout/ui/screens/dex_screen.dart';
import 'package:haru_sprout/ui/screens/egg_arrival.dart';
import 'package:haru_sprout/ui/screens/evolve_scene.dart';
import 'package:haru_sprout/ui/screens/feed_dialog.dart';
import 'package:haru_sprout/ui/screens/goal_achieved.dart';
import 'package:haru_sprout/ui/screens/hall_screen.dart';
import 'package:haru_sprout/ui/widgets/done_early.dart';
import 'package:haru_sprout/ui/widgets/fortune_fruit.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<AppController> _ready({Species species = Species.tiger, DateTime Function()? clock}) async {
  final c = AppController(storage: MemoryStorage(), clock: clock ?? () => DateTime(2026, 12, 7, 20));
  await c.load();
  await c.onboard(goal: '올해 꼭 자격증 시험에 합격하고 매일 운동도 하기', species: species, petName: '보리보리보리보리');
  await c.debugAddSeeds(9000);
  return c;
}

void main() {
  setUpAll(() async {
    final font = File('assets/fonts/GowunDodum-Regular.ttf').readAsBytesSync();
    await (FontLoader('GowunDodum')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });
  final longest = ([...fortunes]..sort((a, b) => b.length.compareTo(a.length))).first;
  final scenes = <String, (Key, Future<void> Function(BuildContext, AppController))>{
    'feed': (const Key('feedOk'), (x, c) async => showFeedDialog(x, c, (await c.feed(snackCatalog[1].id))!)),
    'evolve': (const Key('evolveOk'), (x, c) => showEvolveScene(x, species: Species.tiger, from: 2, to: 3, name: c.state.petName!)),
    'graduation': (const Key('graduationOk'), (x, c) => showGraduation(x, species: Species.tiger, stage: 8, name: c.state.petName!)),
    'event': (const Key('eventOk'), (x, c) => showEventGift(x, eventOn(DateTime(2026, 5, 5), birthday: '05-05', petName: c.state.petName!)!, 300, Species.tiger, 3)),
    'goal': (const Key('goalOk'), (x, c) => showGoalAchieved(x, c.state.goal!)),
    'egg': (const Key('eggNameDone'), (x, c) => showEggArrival(x, species: Species.seasons)),
    'fruit': (const Key('fortuneKeep'), (x, c) => showFortuneFruit(x, tr(longest))),
  };
  for (final lang in AppLang.values) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final scale in const [1.0, 2.0]) {
        for (final e in scenes.entries) {
          testWidgets('${e.key} ${lang.name} ${size.width.toInt()} x$scale', (t) async {
            await initializeDateFormatting();
            t.view.physicalSize = size * 2;
            t.view.devicePixelRatio = 2;
            addTearDown(t.view.reset);
            addTearDown(() => setAppLang(AppLang.ko));
            final c = await _ready();
            await c.setLang(lang.name);
            late BuildContext ctx;
            await t.pumpWidget(MaterialApp(
              theme: ThemeData(fontFamily: 'GowunDodum'),
              builder: (x, child) => MediaQuery(data: MediaQuery.of(x).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
              home: Scaffold(body: Builder(builder: (x) {
                ctx = x;
                return const SizedBox();
              })),
            ));
            var closed = false;
            e.value.$2(ctx, c).then((_) => closed = true);
            for (var i = 0; i < 30; i++) {
              await t.pump(const Duration(milliseconds: 150));
            }
            if (e.key == 'fruit') {
              await t.tapAt(Offset(size.width / 2, size.height / 2));
            }
            for (var i = 0; i < 30; i++) {
              await t.pump(const Duration(milliseconds: 150));
            }
            final ok = find.byKey(e.value.$1);
            expect(ok, findsOneWidget);
            expect(t.widget<FilledButton>(ok).onPressed, isNotNull);
            await t.ensureVisible(ok);
            await t.pump();
            expect(ok.hitTestable(), findsOneWidget, reason: '단추를 누를 수 없음 ${t.getRect(ok)}');
            await t.tap(ok);
            for (var i = 0; i < 6; i++) {
              await t.pump(const Duration(milliseconds: 150));
            }
            expect(closed, isTrue);
          });
        }
        testWidgets('앨범 ${lang.name} ${size.width.toInt()} x$scale', (t) async {
          await initializeDateFormatting();
          t.view.physicalSize = size * 2;
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          addTearDown(() => setAppLang(AppLang.ko));
          final c = await _ready();
          await c.setLang(lang.name);
          await c.achieveGoal();
          await c.switchPet(Species.sprout);
          c.state.dex['tiger'] = 8;
          c.state.fortunes['2026-12-05'] = 0;
          late BuildContext ctx;
          await t.pumpWidget(MaterialApp(
            theme: ThemeData(fontFamily: 'GowunDodum'),
            builder: (x, child) => MediaQuery(data: MediaQuery.of(x).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
            home: Scaffold(body: Builder(builder: (x) {
              ctx = x;
              return AlbumScreen(controller: c);
            })),
          ));
          for (final i in [1, 2, 0]) {
            await t.tap(find.byKey(Key('album-$i')));
            for (var k = 0; k < 5; k++) {
              await t.pump(const Duration(milliseconds: 100));
            }
          }
          showDexDetail(ctx, c, Species.tiger);
          for (var k = 0; k < 8; k++) {
            await t.pump(const Duration(milliseconds: 150));
          }
        });
      }
    }
  }

  testWidgets('진화 장면: 건너뛰어도 새 모습이 환하게 보이고 단추가 눌린다', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (x) {
      ctx = x;
      return const Scaffold();
    })));
    showEvolveScene(ctx, species: Species.cat, from: 1, to: 2, name: '나비');
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    await t.tapAt(const Offset(200, 500));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // 번쩍임 막(흰색)이 남아 있으면 안 된다.
    final white = find.byWidgetPredicate((w) => w is ColoredBox && w.color.a > 0.05 && w.color.r == 1 && w.color.g == 1 && w.color.b == 1);
    expect(white, findsNothing);
  });

  test('쉬러 갔다 온 펫은 한 번만 세고, 기록은 함께한 펫 것만 센다', () async {
    var now = DateTime(2026, 12, 7, 9);
    final c = await _ready(species: Species.cat, clock: () => now);
    final id = c.state.tasks.first.id;
    await c.start(id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    await c.switchPet(Species.sprout);
    await c.start(id);
    now = now.add(const Duration(minutes: 20));
    await c.stop();
    await c.switchPet(Species.cat);
    expect(c.state.petLog.where((e) => e['sp'] == 'cat'), hasLength(1));
    expect(c.petEntryMinutes(c.state.petLog.firstWhere((e) => e['sp'] == 'cat')), 30);
    expect(c.petEntryMinutes(c.state.petLog.firstWhere((e) => e['sp'] == 'sprout')), 20);
    now = now.add(const Duration(days: 2));
    await c.switchPet(Species.sprout);
    now = now.add(const Duration(days: 2));
    await c.switchPet(Species.cat);
    final pets = c.petsBetween('2026-12-01', c.todayKey);
    expect(pets.map((p) => p.species).toSet(), {Species.cat, Species.sprout});
    expect(pets, hasLength(2));
    await c.renamePet('😀😀😀😀😀😀😀😀😀😀');
    expect(c.state.petName, '😀' * 8);
    await c.achieveGoal();
    expect(c.doneGoals.last.top, '학습');
    setAppLang(AppLang.en);
    addTearDown(() => setAppLang(AppLang.ko));
    expect(c.doneGoals.last.top, 'Study');
  });

  test('함께한 100일 선물은 펫마다 받는다', () async {
    var now = DateTime(2026, 1, 10, 9);
    final c = await _ready(species: Species.cat, clock: () => now);
    now = DateTime(2026, 1, 20, 9);
    await c.switchPet(Species.sprout);
    now = DateTime(2026, 4, 20, 9);
    await c.switchPet(Species.cat);
    expect(c.eventToday?.id, 'pet-100');
    expect(await c.claimEvent(), 100);
    expect(await c.claimEvent(), 0);
    now = DateTime(2026, 4, 30, 9);
    await c.switchPet(Species.sprout);
    expect(c.eventToday?.id, 'pet-100');
    expect(await c.claimEvent(), 100);
  });

  testWidgets("'다 했어요' 보너스로 자라면 진화 장면이 나온다", (t) async {
    var now = DateTime(2026, 12, 7, 9);
    final c = await _ready(species: Species.cat, clock: () => now);
    final task = c.state.tasks.first;
    await c.start(task.id);
    now = now.add(const Duration(minutes: 10));
    await c.stop();
    c.state.sunshine = Species.cat.thresholds[1] - 1;
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (x) {
      ctx = x;
      return const SizedBox();
    }))));
    confirmDoneEarly(ctx, c, task);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('confirmDoneEarly')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(c.stage, 2);
    expect(find.byType(EvolveScene), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('간식을 빠르게 두 번 눌러도 한 번만 먹는다', (t) async {
    final c = await _ready(species: Species.cat);
    final before = c.state.seeds;
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: DecorateScreen(controller: c))));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('shopGroup-snack')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    final cookie = find.byKey(const Key('snack-cookie'));
    await t.tap(cookie);
    await t.tap(cookie);
    await t.pump(const Duration(milliseconds: 50));
    expect(before - c.state.seeds, 60);
    expect(c.snacksLeftToday, 2);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('새해 첫날 지난 도장이 있으면 도장을 먼저 알리고, 닫은 뒤에 새해 선물이 나온다', (t) async {
    await initializeDateFormatting();
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    var now = DateTime(2026, 12, 31, 20);
    final store = MemoryStorage();
    final c = AppController(storage: store, clock: () => now);
    await c.load();
    await c.onboard(goal: '하기', species: Species.cat, petName: '나비');
    await c.setTutorialDone(true);
    await c.markEntered();
    await c.start(c.state.tasks.first.id);
    now = now.add(const Duration(minutes: 30));
    await c.stop();
    now = DateTime(2027, 1, 1, 10);
    final c2 = AppController(storage: store, clock: () => now);
    await c2.load();
    expect(c2.autoStamped, isNotEmpty);
    await t.pumpWidget(HaruApp(controller: c2));
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    await settle();
    expect(find.byKey(const Key('stampOk')), findsOneWidget);
    expect(find.byKey(const Key('eventTitle')), findsNothing);
    await t.tap(find.byKey(const Key('stampOk')));
    await settle();
    // 도장 햇살로 알이 깨어나는 장면까지 끝난 뒤에야 선물이 나온다.
    expect(find.byKey(const Key('eventTitle')), findsNothing);
    await settle();
    await settle();
    await t.tap(find.byKey(const Key('evolveOk')));
    await settle();
    expect(find.byKey(const Key('eventTitle')), findsOneWidget);
    await t.tap(find.byKey(const Key('eventOk')));
    await settle();
    expect(find.byKey(const Key('eventTitle')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
