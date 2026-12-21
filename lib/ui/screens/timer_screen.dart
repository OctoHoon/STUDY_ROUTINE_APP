import 'dart:async';

import 'package:flutter/material.dart';
import '../keep_words.dart';
import '../widgets/done_early.dart';

import '../music.dart';
import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../../domain/house.dart';
import '../../domain/furniture.dart';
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
  bool _asked = false;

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

  /// 3시간이 넘으면 계속 하고 있는지 묻는다. 응답이 없으면 3시간 지점에서 멈춘다.
  Future<void> _maybeCheckIn() async {
    final c = widget.controller;
    final a = c.state.active;
    if (a == null || _asked) return;
    if (c.activeElapsed.inMinutes < Rules.sessionCheckMinutes) return;
    _asked = true;
    final cutoff = a.start.add(const Duration(minutes: Rules.sessionCheckMinutes));
    final still = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('아직 하고 있나요?'),
        content: Text(keepWords('3시간째 기록 중이에요. 계속하고 있다면 알려 주세요.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('아까 끝났어요')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('계속 하는 중')),
        ],
      ),
    );
    if (still == false) await _stop(endAt: cutoff);
  }

  Future<void> _stop({DateTime? endAt}) async {
    final c = widget.controller;
    final species = c.state.species!;
    SfxPlayer.play(Sfx.stop);
    final result = await c.stop(endAt: endAt);
    if (result != null && mounted) {
      await showRewardDialog(context, result, species, c);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final a = c.state.active;
    if (a == null) return const SizedBox.shrink();
    final task = c.taskById(a.taskId);
    final cat = task?.category ?? TaskCategory.life;
    final e = c.activeElapsed;
    final tooShort = e.inMinutes < Rules.minCreditedMinutes;
    final species = c.state.species!;
    final stage = species.stageFor(c.state.sunshine);
    final doneToday = task == null ? 0 : c.taskCreditedToday(task.id);
    final canDoneEarly = task != null && task.targetMinutes > 0 && !c.taskDoneToday(task.id);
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
                bubble: c.onBreak ? '잠깐 쉬자~ 기지개 쭉!' : (_wishFor(c, task?.title) ?? _bubbleFor(cat)),
                skyClock: c.skyNow,
                camMode: c.state.houseCam),
            // 기록 중에도 음악을 바로 끌 수 있게.
            Positioned(
              left: 6,
              bottom: 6,
              child: IconButton(
                key: const Key('timerSoundToggle'),
                tooltip: '기록 중 소리 고르기',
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
                  Text(task?.title ?? '기록 중', style: const TextStyle(fontSize: 19, color: inkColor)),
                  Text(
                    '${cat.label} · 오늘 전체 ${c.creditedToday + e.inMinutes}분',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A)),
                  ),
                ]),
              ),
              CurrencyChip(icon: seedIcon, value: e.inMinutes < Rules.minCreditedMinutes ? 0 : e.inMinutes, label: '지금 끝내면 받을 씨앗(대략)', prefix: '+'),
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
          if (c.onBreak && !a.pomodoro)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  '쉬는 중 ${c.breakElapsed.inMinutes}:${(c.breakElapsed.inSeconds % 60).toString().padLeft(2, '0')} · 쉬는 시간은 기록에 안 들어가요',
                  key: const Key('breakNote'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF3E8E46))),
            )
          else if (e.inMinutes < Rules.minCreditedMinutes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${Rules.minCreditedMinutes}분이 지나면 끝낼 수 있어요. 그 전엔 취소만 돼요',
                  key: const Key('minNote'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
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
                          title: const Text('기록을 버릴까요?'),
                          content: Text(keepWords(tooShort
                              ? '지금까지 한 ${e.inMinutes}분은 남지 않아요. ${Rules.minCreditedMinutes}분이 지나면 \'여기까지\'로 남길 수 있어요.'
                              : '지금까지 한 ${e.inMinutes}분은 남지 않아요. 남기려면 \'여기까지\'를 눌러 주세요.')),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('계속하기')),
                            FilledButton(key: const Key('confirmCancel'), onPressed: () => Navigator.pop(ctx, true), child: const Text('버리기')),
                          ],
                        ),
                      );
                      if (ok != true) return;
                    }
                    c.cancelActive();
                  },
                  child: const FittedBox(child: Text('취소', maxLines: 1)),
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
                  label: Text(c.onBreak ? '이어서' : '쉬기', maxLines: 1, style: const TextStyle(color: inkColor)),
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
                    child: const FittedBox(child: Text('다 했어요', maxLines: 1)),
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
                  ),
                  // 5분이 안 되면 끝낼 수 없다(보상도 기록도 안 남아서, 12-21 사용자). 그 전엔 취소만.
                  onPressed: tooShort ? null : _stop,
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: FittedBox(child: Text('여기까지', maxLines: 1, style: TextStyle(fontSize: 16)))),
                ),
              ),
            ])),
          ),
        ]);
        }),
      ),
    );
  }

  /// 할 일에 어울리는 가구(기타 연습 → 통기타 등)가 집에 없으면 펫이 슬쩍 말해 준다(상점으로 이어지게).
  String? _wishFor(AppController c, String? title) {
    final wants = houseItemsForTitle(title);
    if (wants.isEmpty || c.state.house.any((p) => wants.contains(p.itemId))) return null;
    final f = furnitureById(wants.first);
    if (f == null) return null;
    // 사 두고 안 놓았으면 놓아 달라고, 없으면 있으면 좋겠다고.
    return c.owns(f.id) ? '${f.name}, 집에 놓아 주면 같이 할래!' : '${iGa(f.name)} 있으면 더 신날 텐데!';
  }

  String _bubbleFor(TaskCategory c) => switch (c) {
        TaskCategory.study => '집중 중… 방해 금지!',
        TaskCategory.exercise => '헉헉, 같이 운동해요!',
        TaskCategory.hobby => '오늘도 즐겁게!',
        TaskCategory.life => '하나씩 해치우자!',
      };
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
            trailing: sel ? const Icon(Icons.check, color: Color(0xFF3E8E46)) : null,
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
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text('기록하는 동안 들을 소리', style: TextStyle(fontSize: 16, color: inkColor)),
              ),
              item('music', focusSounds['music']!, Icons.music_note),
              item('fire', focusSounds['fire']!, Icons.local_fire_department_outlined),
              item('rain', focusSounds['rain']!, Icons.water_drop_outlined),
              item('birds', focusSounds['birds']!, Icons.flutter_dash),
              item('waves', focusSounds['waves']!, Icons.waves),
              item(null, '소리 끄기', Icons.music_off),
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
                  ? '뽀모도로: 25분 집중, 5분 쉬기'
                  : c.onBreak
                      ? '쉬는 시간 ${mmss(left!)} 남음'
                      : '집중 ${a.pomoDone + 1}번째 · ${mmss(left!)} 남음',
              key: const Key('pomoLabel'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: inkColor),
            ),
          ),
          if (a.pomodoro && c.onBreak)
            TextButton(key: const Key('pomoSkip'), onPressed: c.skipBreak, child: const Text('바로 시작')),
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
