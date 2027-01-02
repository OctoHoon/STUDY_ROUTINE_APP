import '../../l10n/tr.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../sfx.dart';
import '../steady.dart';
import 'settings_sheet.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/mood.dart';
import '../../domain/chatter.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import '../widgets/check_toggle.dart';
import '../widgets/fit_text.dart';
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
import '../keep_words.dart' show keepWords;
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
class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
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
          if (t.check)
            ListTile(
              key: const Key('menuCheck'),
              leading: Icon(c.checkedToday(t.id) ? Icons.undo : Icons.check_circle_outline, color: const Color(0xFF2F7A38)),
              title: Text(c.checkedToday(t.id) ? tr('체크 풀기') : tr('체크하기')),
              onTap: () => Navigator.pop(ctx, 'check'),
            )
          else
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
              leading: const Icon(Icons.check_circle_outline, color: Color(0xFF2F7A38)),
              title: Text(tr('오늘은 다 했어요')),
              subtitle: Text(tr('목표보다 일찍 끝났을 때 달성으로 해요')),
              onTap: () => Navigator.pop(ctx, 'done'),
            ),
        ]),
      ),
    );
    if (!context.mounted || pick == null) return;
    switch (pick) {
      case 'check':
        await toggleTaskCheck(context, c, t);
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

  /// 켜 두기만 해도 시계 바늘·잠든 펫·'하루 마감' 단추가 시각을 따라가게 1분마다, 그리고 앱으로 돌아올 때 다시 그린다.
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minute?.cancel();
    _eventWait?.cancel();
    _pages.dispose();
    super.dispose();
  }

  bool _eventOpen = false;
  Timer? _eventWait;

  /// 특별한 날(생일·기념일·명절)이면 한 번 선물 장면을 띄운다.
  void _maybeEvent() {
    final c = controller;
    if (_eventOpen || !c.state.tutorialDone || !c.state.entered || !c.eventGiftReady) return;
    _eventOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _openEvent());
  }

  Future<void> _openEvent() async {
    if (!mounted) return;
    final c = controller;
    // 지난 도장 알림이나 다른 창이 떠 있으면 겹치지 않게 닫힌 뒤에 띄운다.
    if (c.autoStamped.isNotEmpty || ModalRoute.of(context)?.isCurrent == false) {
      _eventWait = Timer(const Duration(milliseconds: 600), _openEvent);
      return;
    }
    final e = c.eventToday;
    if (e != null && c.eventGiftReady) {
      final ctx = steadyContext(context);
      final seeds = await c.claimEvent();
      if (ctx.mounted) await showEventGift(ctx, e, seeds, c.state.species!, c.stage);
    }
    _eventOpen = false;
  }

  /// 안내는 '오늘' 쪽의 할 일과 시계를 비춘다. '기록' 쪽에서 다시 보기를 누르면 먼저 '오늘'로 넘긴다.
  void _tutorialPage() {
    if (_page == 0 || controller.state.tutorialDone) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pages.hasClients && !controller.state.tutorialDone) _pages.jumpToPage(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final st = c.state;
    final species = st.species!;
    _maybeEvent();
    _tutorialPage();
    final stage = c.stage;
    final next = species.nextThreshold(st.sunshine);
    String hm(int m) =>
        m >= 60 ? '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}' : tr('{p0}분', {'p0': m});
    // 'n 남음' 글귀는 시각(1:01)처럼 읽히지 않게 '1시간 1분'으로.
    final sub = [
      // 단계는 이름 대신 점으로(사용자: '고양이 청소년' 같은 말은 딱딱함).
      // 이름이 종 이름과 같으면(새싹이 · 새싹이) 종 이름은 빼고 점만.
      [
        if ((st.petName ?? '') != species.label && (st.petName ?? '') != species.defaultPetName) species.label,
        '${'●' * (stage + 1)}${'○' * (species.lastStage - stage)}',
      ].join(' '),
      if (c.streak > 0) tr('출석 {p0}일째', {'p0': c.streak}),
    ].join(' · ');

    // 글자를 많이 키우면 막대와 씨앗을 이름 아래 줄로 내린다(좁은 폰에서 이름이 'B…'로 잘리던 것, 1-2 점검).
    final twoRows = MediaQuery.textScalerOf(context).scale(10) > 14;
    final meter = [
      // 다음 모습까지: 이름 옆 작은 햇살 막대 + 남은 시간(12-22 사용자: 긴 문구 대신 이름 옆에).
      // 다 자라면 없다.
      if (next != null) ...[
        EvolveBar(
          progress: species.progressFor(st.sunshine),
          label: tr('{p0} 남음', {'p0': c.timeLeftLabel(next - st.sunshine)}),
        ),
        const SizedBox(width: 10),
      ],
      CurrencyChip(icon: seedIcon, value: st.seeds, label: tr('씨앗')),
    ];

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
                        // 점 그림 대신 단계 숫자로 읽어 준다. 글자를 키우면 단계 점이 잘리지 않게 두 줄까지.
                        if (MediaQuery.textScalerOf(context).scale(10) > 12)
                          Text(sub,
                              semanticsLabel: sub.replaceAll(RegExp('[●○]+'), Species.stageLabel(stage)),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152)))
                        else
                          FitText(sub,
                              alignment: Alignment.centerLeft,
                              semanticsLabel: sub.replaceAll(RegExp('[●○]+'), Species.stageLabel(stage)),
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                      ],
                    ),
                  ),
                  if (!twoRows) ...meter,
                ],
              ),
              if (twoRows) Padding(padding: const EdgeInsets.only(top: 6), child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(children: meter))),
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
              // 펫이 고리 위(낮)나 아래(밤)로 삐져나오는 만큼 시계를 줄여, 카드 높이가 하루 내내 비슷하게
              // (할 일 칸이 첫 화면에 남게).
              final short = MediaQuery.sizeOf(context).height < 740;
              final clockSize = (1 - (short ? 0.22 : 0.15) * petOverhangAt(hourNowOf(c.clock()))) * math.min(math.min(box.maxWidth * 0.88, 340.0), MediaQuery.sizeOf(context).height * (short ? 0.25 : 0.30)); // 키 작은 폰(SE)은 시계를 줄여 시작 단추를 위로
              final goalMin = c.goalCreditedToday;
              // 할 일이 체크만 하는 것뿐인 날은 시간 목표 대신 체크한 수를 보여 준다.
              final checks = c.checkOnlyToday ? c.checkCountToday : null;
              final done = checks != null ? checks.$1 == checks.$2 : goalMin >= c.todayGoalMinutes || (c.tasksToday.isNotEmpty && c.tasksLeftToday == 0);
              // 오늘 요일에 할 일이 없거나 휴가면 목표를 재촉하지 않는다.
              final dayOff = c.isVacationToday || c.restDayToday;
              // 제목 줄 → 시계(펫이 고리 위에 올라서면 시계 칸이 그만큼 위로 늘어나 제목을 가리지 않는다).
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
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
                        Icon(Icons.edit_outlined, size: 16, color: Color(0xFF6F6152)),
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
                    dayOff ? (c.isVacationToday ? tr('오늘은 휴가예요') : tr('오늘은 할 일이 없는 날이에요')) : checks != null ? (done ? tr('오늘 할 일 모두 체크!') : tr('체크할 일 {p0}개 남음', {'p0': checks.$2 - checks.$1})) : done ? tr('오늘 목표 {p0} 달성!', {'p0': fmtHm(c.todayGoalMinutes)}) : tr('목표까지 {p0} 남음', {'p0': fmtHm(math.max(0, c.todayGoalMinutes - goalMin))}),
                    key: const Key('goalLeft'),
                    style: TextStyle(fontSize: 13, color: done || dayOff ? const Color(0xFF2F7A38) : const Color(0xFF6F6152), shadows: const [Shadow(color: Colors.white, blurRadius: 4), Shadow(color: Colors.white, blurRadius: 8)]),
                  ),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
                Center(
                  child: GestureDetector(
                    key: const Key('clockTap'),
                    onTap: () => showTodayRecords(context, c),
                    child: DayClock(
                      key: TutorialKeys.clock,
                      size: clockSize,
                      tight: true,
                      parts: clockPartsOn(c, c.todayKey),
                      nowHour: hourNowOf(c.clock()),
                      done: done && !dayOff,
                      progress: !dayOff && checks != null ? checks.$1 / checks.$2 : dayOff || c.todayGoalMinutes == 0 ? null : (done ? 1.0 : goalMin / c.todayGoalMinutes),
                      label: checks != null && !dayOff && c.creditedToday == 0 ? '${checks.$1}/${checks.$2}' : hm(c.creditedToday),
                      sublabel: dayOff ? tr('푹 쉬어요') : checks != null ? (c.creditedToday == 0 ? tr('체크') : tr('체크 {p0}/{p1}', {'p0': checks.$1, 'p1': checks.$2})) : tr('목표 {p0}%', {'p0': done ? 100 : (100 * goalMin / c.todayGoalMinutes).clamp(0, 100).round()}),
                      species: species,
                      stage: stage,
                    ),
                  ),
                ),
              ]);
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr('오늘 할 일'), maxLines: 1, style: TextStyle(fontSize: 15, color: inkColor)),
                ),
              ),
              // 좁은 폰·영어에선 단추 글자를 줄여 한 줄에 맞춘다.
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton(style: TextButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: onGoTasks, child: Text(tr('편집'))),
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
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () => showDayCloseSheet(context, c),
                      child: Text(c.state.stamps.contains(c.todayKey) && c.perfectReadyToday != null ? tr('보너스 받기') : c.state.stamps.contains(c.todayKey) ? tr('마감 완료 ✓') : tr('하루 마감')),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        // 할 일 칩은 두 줄 칸으로 늘어놓는다(옆으로 밀면 잘려 보여서).
        Padding(
          key: TutorialKeys.tasks,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: LayoutBuilder(builder: (context, box) {
            // 글자를 많이 키우면 이름이 한두 자만 남아서 한 줄에 하나씩 놓는다.
            final w = MediaQuery.textScalerOf(context).scale(10) > 13 ? box.maxWidth : (box.maxWidth - 8) / 2;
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
                    checked: c.checkedToday(t.id),
                    onLongPress: () => _taskMenu(context, t),
                    onPlay: () {
                      if (t.check) {
                        toggleTaskCheck(context, c, t);
                        return;
                      }
                      SfxPlayer.play(Sfx.bellStart); // 학교 종 딩동댕동
                      c.start(t.id);
                    },
                  ),
                ),
              // 오늘 요일이 아닌 할 일은 홈에서 빼고 한 줄로 알린다(할 일 편집에서 바로 시작할 수 있다).
              if (rest > 0)
                InkWell(
                  key: const Key('restTasks'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: onGoTasks,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(keepWords(tr('오늘 쉬는 할 일 {p0}개', {'p0': rest})), style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                      const Icon(Icons.chevron_right, size: 16, color: Color(0xFF6F6152)),
                    ]),
                  ),
                ),
              if (st.tasks.isEmpty)
                SizedBox(
                  width: box.maxWidth,
                  child: OutlinedButton.icon(
                    key: const Key('homeAddTask'),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), side: const BorderSide(color: inkColor, width: 2)),
                    onPressed: onGoTasks,
                    icon: const Icon(Icons.add, size: 18, color: inkColor),
                    label: Text(tr('첫 할 일 만들기'), style: const TextStyle(color: inkColor)),
                  ),
                ),
            ]);
          }),
        ),
        const SizedBox(height: 16),
      ],
    );
    return Column(
      children: [
        // '기록'으로 넘기면 집이 위로 접혀 달력이 화면을 다 쓴다(1-1 사용자: 기록 화면 쓰기 불편).
        AnimatedBuilder(
          animation: _pages,
          builder: (context, house) {
            final page = _pages.hasClients && _pages.position.hasContentDimensions ? _pages.page ?? 0 : _page.toDouble();
            final open = (1 - page).clamp(0.0, 1.0);
            return ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: open,
                child: TickerMode(enabled: open > 0, child: ExcludeSemantics(excluding: open == 0, child: house!)),
              ),
            );
          },
          child: Stack(
          children: [
            HouseStage(
              key: TutorialKeys.room,
              // 키 작은 폰(SE 667)은 집을 낮게 해 시계·시작 단추가 첫 화면에 들어오게(12-22 점검).
              heightFactor: _houseFactor(MediaQuery.sizeOf(context).height) + (species.stageFor(st.sunshine) >= species.lastStage ? (MediaQuery.sizeOf(context).height < 740 ? 0.05 : 0.13) : 0),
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
                species: species,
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
              // 잠 그림이 없는 단계(알·씨앗)는 밤에도 자지 않는다(서서 Zzz는 어색).
              sleeping: c.petSleepingNow && hasAnim(species, species.stageFor(st.sunshine), 'sleep'),
              onWake: c.wakePet,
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
            if (friendsAvailable) Positioned(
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
        ),
        Container(height: 2, color: inkColor),
        _PageSwitch(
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
    this.checked = false,
    this.onLongPress,
  });
  final TaskItem task;
  final int doneMinutes;
  final VoidCallback onPlay;

  /// '다 했어요'로 끝낸 할 일(목표 시간은 못 채웠지만 달성).
  final bool early;

  /// 체크만 하는 할 일을 오늘 체크했나.
  final bool checked;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final col = categoryColors[task.category]!;
    final complete = task.check ? checked : doneMinutes >= task.targetMinutes || early;
    return MergeSemantics(child: Semantics(button: true, checked: task.check ? checked : null, onTapHint: task.check ? (checked ? tr('체크 풀기') : tr('체크하기')) : tr('기록 시작'), child: Material(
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
              if (task.check) CheckMark(done: checked, color: col) else Container(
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
                  // '완료 · 1시간 5분'이 잘리지 않게 넘치는 만큼만 줄인다.
                  // 달성률도 이 줄 끝에 두어 이름이 칸 폭을 다 쓴다(1-1: '영어 단어 외…'로 잘리던 것).
                  Row(children: [
                  Expanded(child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      task.check ? (checked ? tr('오늘 했어요') : tr('누르면 체크')) : complete ? tr('완료 · {p0}', {'p0': fmtHm(doneMinutes)}) : tr('{p0} / {p1}분', {'p0': doneMinutes, 'p1': task.targetMinutes}),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6F6152),
                      ),
                    ),
                  )),
                  const SizedBox(width: 4),
                  Text(
                    early || checked ? '✓' : task.check ? '' : '${task.targetMinutes == 0 ? 0 : (100 * doneMinutes / task.targetMinutes).round()}%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: complete ? const Color(0xFFC98A00) : inkColor,
                    ),
                  ),
                  ]),
                  const SizedBox(height: 3),
                  ExcludeSemantics(child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      key: Key('taskPct-${task.id}'),
                      value: early || checked ? 1.0 : task.check ? 0 : task.targetMinutes == 0 ? 0 : (doneMinutes / task.targetMinutes).clamp(0.0, 1.0),
                      minHeight: 5,
                      color: complete ? const Color(0xFFFFC533) : col,
                      backgroundColor: const Color(0xFFF0E8D8),
                    ),
                  )),
                ],
              ),
              ),
            ],
          ),
        ),
      ),
    )));
  }
}


/// 다음 진화까지 햇살 진행 막대.
class EvolveBar extends StatelessWidget {
  const EvolveBar({super.key, required this.progress, required this.label});
  final double progress;
  final String label;

  @override
  Widget build(BuildContext context) {
    // 이름 옆에 놓는 작은 막대: ☀ + 막대, 아래에 남은 시간.
    return Semantics(container: true, label: tr('다음 모습까지'), child: MergeSemantics(child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          PixelImage(sunIcon, size: 14),
          const SizedBox(width: 4),
          Container(
            key: const Key('evolveBar'),
            width: 84,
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
        ]),
        const SizedBox(height: 2),
        Text(label, maxLines: 1, style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
      ],
    )));
  }
}

/// '오늘 | 기록' 전환 막대. 눌러도 되고 아래 칸을 옆으로 밀어도 된다.
class _PageSwitch extends StatelessWidget {
  const _PageSwitch({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    Widget seg(int i, String label, IconData icon) {
      final on = index == i;
      return Expanded(
        child: Semantics(button: true, selected: on, child: GestureDetector(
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
              Icon(icon, size: 16, color: on ? inkColor : const Color(0xFF6F6152)),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 14, color: on ? inkColor : const Color(0xFF6F6152))),
            ]),
          ),
        )),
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

/// 홈 집 높이 비율: 시계 아래 할 일 칸(▶로 시작)이 첫 화면에 들어오게 화면 키에 맞춘다(12-22, 시작 단추 뺀 뒤).
double _houseFactor(double h) => h < 740 ? 0.64 : (h < 820 ? 0.78 : (h < 900 ? 0.9 : 0.98));
