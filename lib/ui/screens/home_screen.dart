import '../../l10n/tr.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../sfx.dart';
import 'settings_sheet.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/mood.dart';
import '../../domain/chatter.dart';
import '../../domain/branch.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
import '../../data/friend_sync.dart';
import 'friends_screen.dart';
import '../widgets/pet_sprite.dart';
import '../widgets/house_stage.dart';
import '../widgets/tutorial.dart';
import '../widgets/done_early.dart';
import '../widgets/forgot_record.dart';
import '../widgets/goal_editor.dart';
import 'day_close_sheet.dart';
import '../keep_words.dart' show eunNeun, keepWords;
import 'goal_achieved.dart';
import 'records_screen.dart';

/// 집 화면: 방, 하루 시계, 오늘 할 일 칩.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onGoTasks,
    this.onGoShop,
  });
  final AppController controller;
  final VoidCallback onGoTasks;

  /// 꾸미기 버튼: 상점 탭으로 간다(없으면 꾸미기 화면을 띄움).
  final VoidCallback? onGoShop;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// 방은 위에 두고, 아래 칸만 '오늘'과 '기록'을 좌우로 넘긴다.
class _HomeScreenState extends State<HomeScreen> {
  /// 할 일 칩을 길게 누르면: 오늘은 다 했어요 / 되돌리기.
  Future<void> _taskMenu(BuildContext context, TaskItem t) async {
    final c = widget.controller;
    c.markHint('taskMenu');
    // 길게 누르면: 깜빡한 기록 넣기 · 일찍 끝났어요(다 했어요) · 다 한 것 되돌리기.
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(12), child: Text(t.title, style: Theme.of(ctx).textTheme.titleMedium)),
          ListTile(
            key: const Key('menuForgot'),
            leading: const Icon(Icons.history),
            title: Text(tr('기록 추가')),
            subtitle: Text(tr('기록 버튼을 깜빡한 시간을 넣어요')),
            onTap: () => Navigator.pop(ctx, 'forgot'),
          ),
          if (t.targetMinutes > 0 && c.taskDoneEarly(t.id))
            ListTile(
              key: const Key('undoDoneEarly'),
              leading: const Icon(Icons.undo),
              title: Text(tr('다 한 걸로 한 것 되돌리기')),
              onTap: () => Navigator.pop(ctx, 'undo'),
            )
          else if (t.targetMinutes > 0 && !c.taskDoneToday(t.id))
            ListTile(
              key: const Key('menuDoneEarly'),
              leading: const Icon(Icons.check_circle_outline, color: Color(0xFF3E8E46)),
              title: Text(tr('오늘은 다 했어요')),
              subtitle: Text(tr('목표보다 일찍 끝났을 때 달성으로 해요')),
              onTap: () => Navigator.pop(ctx, 'done'),
            ),
        ]),
      ),
    );
    if (!context.mounted || pick == null) return;
    switch (pick) {
      case 'forgot':
        await showForgotRecord(context, c, taskId: t.id);
      case 'undo':
        await c.undoDoneEarly(t.id);
      case 'done':
        await confirmDoneEarly(context, c, t);
    }
  }

  final _pages = PageController();
  int _page = 0;

  AppController get controller => widget.controller;
  VoidCallback get onGoTasks => widget.onGoTasks;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _eventOpen = false;

  /// 특별한 날(생일·기념일·명절)이면 한 번 선물 장면을 띄운다.
  void _maybeEvent() {
    final c = controller;
    if (_eventOpen || !c.state.tutorialDone || !c.state.entered || !c.eventGiftReady) return;
    _eventOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final e = c.eventToday;
      if (!mounted || e == null) return;
      final seeds = await c.claimEvent();
      if (!mounted) return;
      await showEventGift(context, e, seeds, petStageAsset(c.state.species!, c.stage));
      _eventOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final st = c.state;
    final species = st.species!;
    _maybeEvent();
    final stage = c.stage;
    final next = species.nextThreshold(st.sunshine);
    String hm(int m) =>
        m >= 60 ? '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}' : tr('{p0}분', {'p0': m});
    // 'n 남음' 글귀는 시각(1:01)처럼 읽히지 않게 '1시간 1분'으로.
    String hmL(int m) => m < 60 ? tr('{p0}분', {'p0': m}) : (m % 60 == 0 ? tr('{p0}시간', {'p0': m ~/ 60}) : tr('{p0}시간 {p1}분', {'p0': m ~/ 60, 'p1': m % 60}));
    final sub = [
      // 단계는 이름 대신 점으로(사용자: '고양이 청소년' 같은 말은 딱딱함).
      // 이름이 종 이름과 같으면(새싹이 · 새싹이) 종 이름은 빼고 점만.
      [
        if ((st.petName ?? '') != species.label && (st.petName ?? '') != species.defaultPetName) species.label,
        '${'●' * (stage + 1)}${'○' * (species.lastStage - stage)}',
      ].join(' '),
      if (st.branch != null) tr('{p0} 갈래', {'p0': st.branch!.branchLabel}),
      if (c.streak > 0) tr('출석 {p0}일째', {'p0': c.streak}),
    ].join(' · ');

    final todayList = ListView(
      key: const Key('todayPage'),
      padding: EdgeInsets.zero,
      children: [
        // 펫 이름·재화 한 줄, 그 아래 진화 막대를 화면 폭 그대로.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          key: const Key('petNameTap'),
                          onTap: () => _editName(context),
                          child: Text(
                            st.petName ?? species.defaultPetName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 19, color: inkColor),
                          ),
                        ),
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A)),
                        ),
                      ],
                    ),
                  ),
                  CurrencyChip(icon: seedIcon, value: st.seeds, label: tr('씨앗')),
                  // 햇살 모은 총량은 보이지 않고, 아래 막대에 이번 단계 진행만 보인다.
                ],
              ),
              const SizedBox(height: 8),
              if (next == null)
                _GrownCard(key: TutorialKeys.evolve, name: st.petName ?? species.defaultPetName, eggOpen: c.eggShopOpen)
              else
              EvolveBar(
                key: TutorialKeys.evolve,
                progress: species.progressFor(st.sunshine),
                label: tr('다음 모습까지 햇살 {p0}/{p1}', {'p0': species.stepProgress(st.sunshine)!.$1, 'p1': species.stepProgress(st.sunshine)!.$2}) +
                    tr(' ({p0} 남음)', {'p0': Species.timeForSunshine(next - st.sunshine)}) +
                    (species.hasLongSteps ? tr(' · 작은 변화 {p0}/{p1}', {'p0': c.longStep, 'p1': Species.longSteps}) : ''),
              ),
            ],
          ),
        ),
        // 오늘 기록 카드: 하루 시계 + 분류별 막대.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: inkColor, width: 2),
              boxShadow: const [BoxShadow(offset: Offset(0, 3), color: inkColor)],
            ),
            child: LayoutBuilder(builder: (context, box) {
              // 할 일 위에 두는 오늘 기록 카드: 가운데 큰 시계, 아래 분류별 막대(두 칸씩).
              // 밤에 펫이 고리 아래로 내려오는 만큼 시계를 조금 줄여, 시작 단추가 첫 화면에 남게 한다(12-22 점검).
              final clockSize = (1 - 0.15 * petDropAt(hourNowOf(c.clock()))) * math.min(math.min(box.maxWidth * 0.88, 340.0), MediaQuery.sizeOf(context).height < 740 ? MediaQuery.sizeOf(context).height * 0.33 : 340.0); // 키 작은 폰(SE)은 시계를 줄여 시작 단추를 위로
              final goalMin = c.goalCreditedToday;
              final done = goalMin >= c.todayGoalMinutes || (c.tasksToday.isNotEmpty && c.tasksLeftToday == 0);
              // 다음 할 일 바로 시작(할 일 칩이 화면 아래로 밀려 있어도 첫 화면에서 시작할 수 있게, 12-20 점검).
              final quick = c.state.active != null ? null : c.tasksToday.where((t) => t.targetMinutes > 0 && !c.taskDoneToday(t.id)).firstOrNull;
              // 제목 줄은 시계 위에 얹는다(낮에 고리 위를 걷는 펫이 글자를 덮지 않게).
              return Stack(clipBehavior: Clip.none, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 20),
                // 시계 위쪽 빈 띠(낮에 펫이 걷는 자리)는 제목 줄과 겹치게 올리고, 아래 빈 띠도 줄인다.
                Transform.translate(
                  offset: Offset(0, -clockSize * 0.07),
                  child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 0.86,
                  child: Padding(
                    padding: EdgeInsets.zero,
                    child: GestureDetector(
                      key: const Key('clockTap'),
                      onTap: () => showTodayRecords(context, c),
                      child: DayClock(
                      key: TutorialKeys.clock,
                      size: clockSize,
                      parts: clockPartsOn(c, c.todayKey),
                      nowHour: hourNowOf(c.clock()),
                      done: done,
                      progress: c.todayGoalMinutes == 0 ? null : (done ? 1.0 : goalMin / c.todayGoalMinutes),
                      label: hm(c.creditedToday),
                      sublabel: tr('목표 {p0}%', {'p0': done ? 100 : (100 * goalMin / c.todayGoalMinutes).clamp(0, 100).round()}),
                      species: species,
                      stage: stage,
                    ),
                    ),
                  ),
                ),
                ),
                // 다음 할 일 바로 시작 단추 자리. 단추는 아래 Stack 위에 얹어 시계 고리 아래 끝에 걸친다
                // (Align으로 넘치게 두면 넘친 부분은 눌리지 않았다, 12-21).
                if (quick != null) SizedBox(height: _petAtBottom(c) ? 40 : 20),
              ]),
              // 시계 고리 아래 끝에 살짝 걸쳐 첫 화면에 보이게 한다. 자정 무렵엔 펫이 고리 맨 아래라 고리 밖으로.
              if (quick case final next?)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _petAtBottom(c) ? 4 : 10,
                  child: Center(
                    child: ConstrainedBox(
                    // 할 일 이름이 길어도 카드 밖으로 넘치지 않게 줄임표로.
                    constraints: BoxConstraints(maxWidth: box.maxWidth - 12),
                    child: FilledButton.icon(
                      key: const Key('quickStart'),
                      style: FilledButton.styleFrom(
                        backgroundColor: categoryColors[next.category],
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: inkColor, width: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      ),
                      onPressed: () {
                        SfxPlayer.play(Sfx.bellStart);
                        c.start(next.id);
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                      // 이름이 길면 이름만 줄이고 남은 시간은 늘 보이게.
                      label: DefaultTextStyle.merge(
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        // 이름은 길면 줄임표, 그래도 넘치면(큰 글씨) 통째로 조금 줄인다.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            // 영어는 '시작'이 이름 앞에 온다(Start Study · 1h left).
                            if (appLang != AppLang.ko) Text(tr('quick::시작')),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 150),
                              child: Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            Text(tr(' 시작 · {p0} 남음', {'p0': hmL(math.max(0, next.targetMinutes - c.taskCreditedToday(next.id)))}), maxLines: 1),
                          ]),
                        ),
                      ),
                        ),
                    ),
                  ),
                ),
              Positioned(left: 0, right: 0, top: 0, child: Row(children: [
                  // 제목을 눌러도 오늘 기록 목록(고치기·추가)이 열린다. 연필로 고칠 수 있다는 걸 보여 준다.
                  InkWell(
                    key: const Key('todayRecTitle'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showTodayRecords(context, c),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(tr('오늘 기록'), style: TextStyle(fontSize: 15, color: inkColor, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.white, blurRadius: 4), Shadow(color: Colors.white, blurRadius: 8)])),
                        SizedBox(width: 4),
                        Icon(Icons.edit_outlined, size: 16, color: Color(0xFF8A7A6A)),
                      ]),
                    ),
                  ),
                  // 좁은 폰·큰 글씨에선 넘치지 않게 글자를 줄인다.
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                    done ? tr('오늘 목표 {p0} 달성!', {'p0': hmL(c.todayGoalMinutes)}) : tr('목표까지 {p0} 남음', {'p0': hmL(math.max(0, c.todayGoalMinutes - goalMin))}),
                    key: const Key('goalLeft'),
                    style: TextStyle(fontSize: 13, color: done ? const Color(0xFF3E8E46) : const Color(0xFF8A7A6A), shadows: const [Shadow(color: Colors.white, blurRadius: 4), Shadow(color: Colors.white, blurRadius: 8)]),
                  ),
                      ),
                    ),
                  ),
                ])),
              ]);
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  tr('오늘 할 일'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, color: inkColor),
                ),
              ),
              TextButton(onPressed: onGoTasks, child: Text(tr('편집'))),
              if (c.canStampToday &&
                  (c.clock().hour >= 18 || c.clock().hour < 4 || c.goalMetOn(c.todayKey)))
                FilledButton.icon(
                  key: TutorialKeys.close,
                  style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => showDayCloseSheet(context, c),
                  icon: const Icon(Icons.approval, size: 16),
                  label: Text(tr('하루 마감')),
                )
              else
                TextButton(
                  key: TutorialKeys.close,
                  onPressed: () => showDayCloseSheet(context, c),
                  child: Text(c.state.stamps.contains(c.todayKey) ? tr('마감 완료 ✓') : tr('하루 마감')),
                ),
            ],
          ),
        ),
        // 할 일 칩은 두 줄 칸으로 늘어놓는다(옆으로 밀면 잘려 보여서).
        Padding(
          key: TutorialKeys.tasks,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 8) / 2;
            final rest = st.tasks.length - c.tasksToday.length;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in c.tasksToday)
                SizedBox(
                  width: w,
                  child: _TaskChip(
                    key: Key('taskChip-${t.id}'),
                    task: t,
                    doneMinutes: c.taskCreditedToday(t.id),
                    early: c.taskDoneEarly(t.id),
                    onLongPress: () => _taskMenu(context, t),
                    onPlay: () {
                      SfxPlayer.play(Sfx.bellStart); // 학교 종 딩동댕동
                      c.start(t.id);
                    },
                  ),
                ),
              // 오늘 요일이 아닌 할 일은 홈에서 빼고 한 줄로 알린다(할 일 편집에서 바로 시작할 수 있다).
              if (rest > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 2),
                  child: Text(keepWords(tr('오늘 쉬는 할 일 {p0}개', {'p0': rest})),
                      key: const Key('restTasks'), style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
                ),
            ]);
          }),
        ),
        const SizedBox(height: 16),
      ],
    );
    return Column(
      children: [
        Stack(
          children: [
            HouseStage(
              key: TutorialKeys.room,
              // 키 작은 폰(SE 667)은 집을 낮게 해 시계·시작 단추가 첫 화면에 들어오게(12-22 점검).
              heightFactor: MediaQuery.sizeOf(context).height < 740 ? 0.74 : 1.0,
              species: species,
              stage: stage,
              placements: st.house,
              rooms: st.rooms,
              roomThemes: st.roomThemes,
              roomFloors: st.roomFloors,
              wall: st.wall,
              buddies: [for (final (s, n) in c.housemates) HouseBuddy(s, n)],
              motto: st.goal,
              doorPlate: tr('{p0}네 집', {'p0': (st.petName ?? '').trim().isEmpty ? species.defaultPetName : st.petName!.trim()}),
              entrance: !st.entered,
              onEntered: c.markEntered,
              onMottoTap: () => _editGoal(context),
              bubble: c.mood.line,
              bubbleLines: petLines(ChatterContext(
                seed: st.species == Species.sprout,
                mood: c.mood,
                hour: c.skyNow().hour,
                stage: stage,
                lastStage: species.lastStage,
                creditedToday: c.goalCreditedToday,
                goalMinutes: c.todayGoalMinutes,
                tasksLeft: c.tasksLeftToday,
                streak: c.streak,
                canStamp: c.canStampToday,
                snacksLeft: c.snacksLeftToday,
                freeSnack: c.freeSnackReady,
              )),
              greetLine: c.takeGreeting(),
              interactive: true,
              mood: switch (c.mood) {
                Mood.missedYou || Mood.sulky => 'sulk',
                Mood.happy when c.goalMetOn(c.todayKey) => 'cheer',
                _ => null,
              },
              sleeping: c.petSleepingNow,
              skyClock: c.skyNow,
              camMode: st.houseCam,
              onCamMode: c.setHouseCam,
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: IconButton(
                key: const Key('soundToggle'),
                tooltip: st.soundOn || st.musicOn ? tr('소리 모두 끄기') : tr('소리 켜기'),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xCCFFFBF2),
                  side: const BorderSide(color: inkColor, width: 2),
                ),
                // 효과음과 배경음을 한꺼번에 끄고 켠다(따로는 설정에서).
                onPressed: () async {
                  final on = !(st.soundOn || st.musicOn);
                  await c.setSound(on);
                  await c.setMusic(on: on);
                  SfxPlayer.enabled = on;
                  SfxPlayer.play(Sfx.tap);
                },
                icon: Icon(
                  st.soundOn || st.musicOn ? Icons.volume_up : Icons.volume_off,
                  size: 18,
                  color: inkColor,
                ),
              ),
            ),
            Positioned(
              left: 54,
              bottom: 6,
              child: IconButton(
                key: const Key('settingsButton'),
                tooltip: tr('설정'),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xCCFFFBF2),
                  side: const BorderSide(color: inkColor, width: 2),
                ),
                onPressed: () {
                  SfxPlayer.play(Sfx.tap);
                  showSettingsSheet(context, c);
                },
                icon: const Icon(Icons.settings, size: 18, color: inkColor),
              ),
            ),
            // 친구: 받은 요청이 있으면 빨간 점.
            Positioned(
              left: 102,
              bottom: 6,
              child: ListenableBuilder(
                listenable: friendService,
                builder: (context, _) => Badge(
                  isLabelVisible: friendService.incoming.isNotEmpty,
                  smallSize: 10,
                  backgroundColor: const Color(0xFFE05A4E),
                  child: IconButton(
                    key: const Key('friendsButton'),
                    tooltip: tr('친구'),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xCCFFFBF2),
                      side: const BorderSide(color: inkColor, width: 2),
                    ),
                    onPressed: () {
                      SfxPlayer.play(Sfx.tap);
                      openFriends(context, c, friendService);
                    },
                    icon: const Icon(Icons.people_alt_rounded, size: 18, color: inkColor),
                  ),
                ),
              ),
            ),
          ],
        ),
        Container(height: 2, color: inkColor),
        _PageSwitch(
          key: TutorialKeys.pager,
          index: _page,
          onTap: (i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
        ),
        Expanded(
          child: PageView(
            key: const Key('homePager'),
            controller: _pages,
            onPageChanged: (i) => setState(() => _page = i),
            children: [todayList, RecordsScreen(controller: c)],
          ),
        ),
      ],
    );
  }

  Future<void> _editGoal(BuildContext context) => showGoalEditor(context, controller);

  Future<void> _editName(BuildContext context) async {
    final t = TextEditingController(text: controller.state.petName);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('이름 바꾸기')),
        content: TextField(key: const Key('petNameField'), controller: t, maxLength: Rules.maxPetNameChars, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('취소'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, t.text), child: Text(tr('바꾸기'))),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty) await controller.renamePet(v);
  }
}

class _TaskChip extends StatelessWidget {
  const _TaskChip({
    super.key,
    required this.task,
    required this.doneMinutes,
    required this.onPlay,
    this.early = false,
    this.onLongPress,
  });
  final TaskItem task;
  final int doneMinutes;
  final VoidCallback onPlay;

  /// '다 했어요'로 끝낸 할 일(목표 시간은 못 채웠지만 달성).
  final bool early;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final col = categoryColors[task.category]!;
    final complete = doneMinutes >= task.targetMinutes || early;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPlay,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: inkColor, width: 2),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(offset: Offset(0, 2), color: inkColor)],
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: complete ? const Color(0xFFDDDDDD) : col,
                  shape: BoxShape.circle,
                  border: Border.all(color: inkColor, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Center(child: PixelImage(playIcon, size: 14)),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: inkColor),
                  ),
                  Text(
                    complete ? tr('완료 · {p0}분', {'p0': doneMinutes}) : tr('{p0} / {p1}분', {'p0': doneMinutes, 'p1': task.targetMinutes}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8A7A6A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      key: Key('taskPct-${task.id}'),
                      value: early ? 1.0 : task.targetMinutes == 0 ? 0 : (doneMinutes / task.targetMinutes).clamp(0.0, 1.0),
                      minHeight: 5,
                      color: complete ? const Color(0xFFFFC533) : col,
                      backgroundColor: const Color(0xFFF0E8D8),
                    ),
                  ),
                ],
              ),
              ),
              const SizedBox(width: 6),
              Text(
                early ? '✓' : '${task.targetMinutes == 0 ? 0 : (100 * doneMinutes / task.targetMinutes).round()}%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: complete ? const Color(0xFFC98A00) : inkColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 다 자란 뒤 진화 막대 자리: 햇살 대신 다 자랐다는 표시와 다음에 할 수 있는 일.
class _GrownCard extends StatelessWidget {
  const _GrownCard({super.key, required this.name, required this.eggOpen});
  final String name;
  final bool eggOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('grownCard'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3C4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE0A800), width: 1.5),
      ),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: tr('🎓 {p0}, 다 자랐어요!  ', {'p0': name}), style: const TextStyle(fontWeight: FontWeight.bold, color: inkColor)),
          TextSpan(
            text: eggOpen ? tr('상점 \'알\'에서 새 친구를 데려올 수 있어요. {p0|은} 앨범 도감에 남아요.', {'p0': name}) : tr('이제 기록은 씨앗으로 모여요.'),
            style: const TextStyle(color: Color(0xFF8A7A6A)),
          ),
        ]),
        style: const TextStyle(fontSize: 12, height: 1.35),
      ),
    );
  }
}

/// 다음 진화까지 햇살 진행 막대.
class EvolveBar extends StatelessWidget {
  const EvolveBar({super.key, required this.progress, required this.label});
  final double progress;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            PixelImage(sunIcon, size: 14),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                key: const Key('evolveBar'),
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: inkColor, width: 1.5),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC533),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 18, top: 1),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A)),
          ),
        ),
      ],
    );
  }
}

/// '오늘 | 기록' 전환 막대. 눌러도 되고 아래 칸을 옆으로 밀어도 된다.
class _PageSwitch extends StatelessWidget {
  const _PageSwitch({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    Widget seg(int i, String label, IconData icon) {
      final on = index == i;
      return Expanded(
        child: GestureDetector(
          key: Key('page-$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            SfxPlayer.play(Sfx.tap);
            onTap(i);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFD24A) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: on ? Border.all(color: inkColor, width: 2) : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 16, color: on ? inkColor : const Color(0xFF8A7A6A)),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 14, color: on ? inkColor : const Color(0xFF8A7A6A))),
            ]),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFFFF6DA),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(children: [
        seg(0, tr('오늘'), Icons.wb_sunny_outlined),
        const SizedBox(width: 8),
        seg(1, tr('기록'), Icons.calendar_month_outlined),
      ]),
    );
  }
}

/// 시계 고리의 펫이 맨 아래(자정 앞뒤)에 있나: 고리 아래에 걸친 '시작' 단추와 겹치는 때.
bool _petAtBottom(AppController c) {
  // 펫이 고리 아래로 내려와 있을 때(밤 반쪽)는 시작 단추를 펫 아래로.
  return petDropAt(hourNowOf(c.clock())) > 0.8;
}
