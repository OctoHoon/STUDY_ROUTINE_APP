import '../../l10n/tr.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../keep_words.dart';
import '../widgets/done_early.dart';

import '../music.dart';
import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/chatter.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../../domain/house.dart';
import '../../domain/furniture.dart';
import '../steady.dart';
import '../widgets/check_in.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
import '../widgets/focus_clock.dart';
import '../widgets/house_stage.dart';
import 'reward_dialog.dart';

/// 기록 중 화면. 캐릭터가 같은 활동을 한다.
class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  Timer? _tick;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) async {
      final turn = await widget.controller.pomodoroTick();
      if (turn != null) SfxPlayer.play(turn == 'break' ? Sfx.goal : Sfx.start);
      if (!mounted) return;
      setState(() {});
      _maybeCheckIn();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// 오래 켜 둔 기록이면 아직 하고 있는지, 끝났으면 얼마나 했는지 묻는다.
  Future<void> _maybeCheckIn() async {
    final c = widget.controller;
    if (_asking || !c.needsCheckIn || ModalRoute.of(context)?.isCurrent == false) return;
    _asking = c.holdMissed = true;
    final answer = await showCheckIn(context, c);
    switch (answer) {
      case CheckInKeep():
        await c.keepGoing();
      case CheckInEnd(:final minutes):
        await _stop(endAt: c.activeEndAt(minutes));
      case CheckInDiscard():
        await c.cancelActive();
      case null:
    }
    _asking = c.holdMissed = false;
    // 지난 날 기록이었으면 그날 도장을 찍는다(MainShell이 알려 준다).
    await c.settleMissedDays();
  }

  Future<void> _stop({DateTime? endAt}) async {
    final c = widget.controller;
    final species = c.state.species!;
    final ctx = steadyContext(context); // 저장하는 사이 이 화면은 홈으로 바뀐다
    SfxPlayer.play(Sfx.stop);
    final result = await c.stop(endAt: endAt);
    if (result != null && ctx.mounted) {
      await showRewardDialog(ctx, result, species, c);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final a = c.state.active;
    if (a == null) return const SizedBox.shrink();
    final task = c.taskById(a.taskId);
    final cat = task?.category ?? TaskCategory.life;
    // 잊고 켜 둔 기록은 답을 듣기 전까지 '50시간' 같은 숫자를 보여 주지 않는다.
    final forgotten = c.activeForgotten;
    final e = forgotten ? Duration.zero : c.activeElapsed;
    final tooShort = e.inMinutes < Rules.minCreditedMinutes;
    final species = c.state.species!;
    final stage = species.stageFor(c.state.sunshine);
    final doneToday = task == null ? 0 : c.taskCreditedToday(task.id);
    // 이번 기록까지 더해 목표를 채웠으면 '여기까지'로 끝내면 되니 '다 했어요'는 감춘다.
    final canDoneEarly = task != null && task.targetMinutes > 0 && !c.taskDoneToday(task.id) && doneToday + e.inMinutes < task.targetMinutes;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EC),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
        // 작은 폰에서도 여기까지 버튼이 화면 안에 보이게 시계 크기를 남은 높이에 맞춘다.
        final houseH = box.maxWidth * (336 / 480) + 24;
        // 뽀모도로는 뺐다(12-18). 예전에 켠 채 진행 중인 기록만 막대를 보여 끌 수 있게 한다.
        final pomoH = a.pomodoro ? 64.0 : 0.0;
        final ring = (box.maxHeight - houseH - 72 - pomoH - 96).clamp(150.0, 260.0);
        return ListView(padding: EdgeInsets.zero, children: [
          Stack(children: [
            HouseStage(
                species: species,
                stage: stage,
                placements: c.state.house,
                rooms: c.state.rooms,
                roomThemes: c.state.roomThemes,
                roomFloors: c.state.roomFloors,
                wall: c.state.wall,
                motto: c.state.goal,
                buddies: [for (final (s, n) in c.housemates) HouseBuddy(s, n)],
                activity: c.onBreak ? null : cat,
                activityTitle: task?.title,
                activitySeed: c.state.active?.start.millisecondsSinceEpoch,
                bubble: c.onBreak ? tr('잠깐 쉬자~ 기지개 쭉!') : _activityBubble(c, task?.title, cat, e.inMinutes),
                skyClock: c.skyNow,
                camMode: c.state.houseCam),
            // 기록 중에도 음악을 바로 끌 수 있게.
            Positioned(
              left: 6,
              bottom: 6,
              child: IconButton(
                key: const Key('timerSoundToggle'),
                tooltip: tr('기록 중 소리 고르기'),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xCCFFFBF2),
                  side: const BorderSide(color: inkColor, width: 2),
                ),
                // 기록 중 소리(활동 음악·백색소음·끄기)를 고른다. 집 음악 설정은 그대로.
                onPressed: () => showFocusSoundSheet(context, c),
                icon: Icon(
                    !(c.state.focusMusicOn && c.state.musicOn)
                        ? Icons.music_off
                        : c.state.focusSound == 'music'
                            ? Icons.music_note
                            : Icons.graphic_eq,
                    size: 18,
                    color: inkColor),
              ),
            ),
          ]),
          Container(height: 2, color: inkColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task?.title ?? tr('기록 중'), style: const TextStyle(fontSize: 19, color: inkColor)),
                  Text(
                    forgotten ? cat.label : tr('{p0} · 오늘 전체 {p1}', {'p0': cat.label, 'p1': fmtHm(c.creditedToday + e.inMinutes)}),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152)),
                  ),
                ]),
              ),
              CurrencyChip(icon: seedIcon, value: e.inMinutes < Rules.minCreditedMinutes ? 0 : e.inMinutes, label: tr('지금 끝내면 받을 씨앗(대략)'), prefix: '+'),
            ]),
          ),
          if (c.state.active!.pomodoro) _PomodoroBar(controller: c),
          // 기록 중엔 하루 시계 대신 이 활동 목표 한 바퀴짜리 타이머(사용자 제안).
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: FocusClock(
                elapsed: e,
                doneBefore: doneToday,
                targetMinutes: task?.targetMinutes ?? 60,
                color: categoryColors[cat]!,
                species: species,
                stage: stage,
                size: ring,
              ),
            ),
          ),
          if (forgotten)
            const SizedBox.shrink()
          else if (c.onBreak && !a.pomodoro)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  tr('쉬는 중 {p0}:{p1} · 쉬는 시간은 기록에 안 들어가요', {'p0': c.breakElapsed.inMinutes, 'p1': (c.breakElapsed.inSeconds % 60).toString().padLeft(2, '0')}),
                  key: const Key('breakNote'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF2F7A38))),
            )
          else if (e.inMinutes < Rules.minCreditedMinutes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('{p0}분이 지나면 끝낼 수 있어요. 그 전엔 취소만 돼요', {'p0': Rules.minCreditedMinutes}),
                  key: const Key('minNote'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(height: 52, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                  // 1분 넘게 한 기록은 실수로 버리지 않게 한 번 묻는다.
                  onPressed: () async {
                    if (e.inMinutes >= 1) {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(tr('기록을 버릴까요?')),
                          content: Text(keepWords(tooShort
                              ? tr('지금까지 한 {p0}분은 남지 않아요. {p1}분이 지나면 \'여기까지\'로 남길 수 있어요.', {'p0': e.inMinutes, 'p1': Rules.minCreditedMinutes})
                              : tr('지금까지 한 {p0|은} 남지 않아요. 남기려면 \'여기까지\'를 눌러 주세요.', {'p0': fmtHm(e.inMinutes)}))),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('계속하기'))),
                            FilledButton(key: const Key('confirmCancel'), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('버리기'))),
                          ],
                        ),
                      );
                      if (ok != true) return;
                    }
                    c.cancelActive();
                  },
                  child: FittedBox(child: Text(tr('취소'), maxLines: 1)),
                ),
              ),
              const SizedBox(width: 8),
              // 잠깐 쉬기(일시정지): 쉬는 동안은 기록에 안 들어가고 펫도 쉰다.
              Expanded(
                flex: 4,
                child: OutlinedButton.icon(
                  key: const Key('pauseButton'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: c.onBreak ? const Color(0xFFE6F4E2) : null,
                    side: const BorderSide(color: inkColor, width: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  onPressed: () => c.onBreak ? c.resumeActive() : c.pauseActive(),
                  icon: Icon(c.onBreak ? Icons.play_arrow : Icons.pause, size: 18, color: inkColor),
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text(c.onBreak ? tr('이어서') : tr('쉬기'), maxLines: 1, style: const TextStyle(color: inkColor))),
                ),
              ),
              // 목표보다 일찍 끝났을 때: 끝내면서 오늘 이 할 일을 달성으로(12-20). 끝내기와 같은 줄(사용자 요청).
              if (canDoneEarly) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: OutlinedButton(
                    key: const Key('doneEarlyButton'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFE6F4E2),
                      foregroundColor: const Color(0xFF2F7A37),
                      side: const BorderSide(color: inkColor, width: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    onPressed: tooShort ? null : () => confirmDoneEarly(context, c, task),
                    child: FittedBox(child: Text(tr('다 했어요'), maxLines: 1)),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                flex: canDoneEarly ? 6 : 8,
                child: FilledButton(
                  key: const Key('stopButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD24A),
                    foregroundColor: inkColor,
                    side: const BorderSide(color: inkColor, width: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  // 5분이 안 되면 끝낼 수 없다(보상도 기록도 안 남아서, 12-21 사용자). 그 전엔 취소만.
                  onPressed: tooShort ? null : _stop,
                  child: Padding(padding: EdgeInsets.symmetric(horizontal: 2), child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('여기까지'), maxLines: 1, style: TextStyle(fontSize: 16)))),
                ),
              ),
            ])),
          ),
        ]);
        }),
      ),
    );
  }

  /// 가구 이야기는 처음 몇 분만, 그 뒤로는 응원하는 말.
  String _activityBubble(AppController c, String? title, TaskCategory cat, int minutes) =>
      (minutes < 3 ? _wishFor(c, title) : null) ?? activityLine(cat.name, minutes);

  /// 할 일에 어울리는 가구(기타 연습 → 통기타 등)가 집에 없으면 펫이 슬쩍 말해 준다(상점으로 이어지게).
  String? _wishFor(AppController c, String? title) {
    final wants = houseItemsForTitle(title);
    if (wants.isEmpty || c.state.house.any((p) => wants.contains(p.itemId))) return null;
    final f = furnitureById(wants.first);
    if (f == null) return null;
    // 사 두고 안 놓았으면 놓아 달라고, 없으면 있으면 좋겠다고.
    return c.owns(f.id) ? tr('{p0}, 집에 놓아 주면 같이 할래!', {'p0': f.name}) : tr('{p0|이} 있으면 더 신날 텐데!', {'p0': f.name});
  }
}

/// 기록 중 소리 고르기: 활동 음악, 장작·빗소리·새소리·파도, 끄기.
Future<void> showFocusSoundSheet(BuildContext context, AppController c) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final on = c.state.focusMusicOn && c.state.musicOn;
        Widget item(String? key, String label, IconData icon) {
          final sel = key == null ? !on : on && c.state.focusSound == key;
          return ListTile(
            key: Key('focusSound-${key ?? 'off'}'),
            leading: Icon(icon, color: inkColor),
            title: Text(label),
            trailing: sel ? const Icon(Icons.check, color: Color(0xFF2F7A38)) : null,
            onTap: () async {
              if (key == null) {
                await c.setMusic(focus: false);
              } else {
                await c.setMusic(focus: true, on: true, sound: key);
              }
            },
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(tr('기록하는 동안 들을 소리'), style: TextStyle(fontSize: 16, color: inkColor)),
              ),
              item('music', tr(focusSounds['music']!), Icons.music_note),
              item('fire', tr(focusSounds['fire']!), Icons.local_fire_department_outlined),
              item('rain', tr(focusSounds['rain']!), Icons.water_drop_outlined),
              item('birds', tr(focusSounds['birds']!), Icons.flutter_dash),
              item('waves', tr(focusSounds['waves']!), Icons.waves),
              item(null, tr('소리 끄기'), Icons.music_off),
              const SizedBox(height: 8),
            ]),
          ),
        );
      },
    ),
  );
}

/// 공부 기록 중 뽀모도로: 켜면 25분 집중 → 5분 쉬기를 되풀이한다. 쉬는 시간은 기록에서 뺀다.
class _PomodoroBar extends StatelessWidget {
  const _PomodoroBar({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final a = c.state.active!;
    String mmss(Duration d) => '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    final left = c.pomodoroLeft;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: c.onBreak ? const Color(0xFFE6F4FF) : const Color(0xFFFFF1E6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: a.pomodoro ? inkColor : const Color(0xFFEADFCB), width: a.pomodoro ? 2 : 1),
        ),
        child: Row(children: [
          Text(c.onBreak ? '☕' : '🍅', style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              !a.pomodoro
                  ? tr('뽀모도로: 25분 집중, 5분 쉬기')
                  : c.onBreak
                      ? tr('쉬는 시간 {p0} 남음', {'p0': mmss(left!)})
                      : tr('집중 {p0}번째 · {p1} 남음', {'p0': a.pomoDone + 1, 'p1': mmss(left!)}),
              key: const Key('pomoLabel'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: inkColor),
            ),
          ),
          if (a.pomodoro && c.onBreak)
            TextButton(key: const Key('pomoSkip'), onPressed: c.skipBreak, child: Text(tr('바로 시작'))),
          Switch(
            key: const Key('pomoSwitch'),
            value: a.pomodoro,
            onChanged: (v) {
              SfxPlayer.play(Sfx.tap);
              c.setPomodoro(v);
            },
          ),
        ]),
      ),
    );
  }
}
