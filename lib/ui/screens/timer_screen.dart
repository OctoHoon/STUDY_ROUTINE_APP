import 'dart:async';

import 'package:flutter/material.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
import '../widgets/focus_clock.dart';
import '../widgets/room_stage.dart';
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
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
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
        content: const Text('3시간째 기록 중이에요. 계속하고 있다면 알려 주세요.'),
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
    final species = c.state.species!;
    final stage = species.stageFor(c.state.sunshine);
    final doneToday = task == null ? 0 : c.taskCreditedToday(task.id);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EC),
      body: SafeArea(
        child: ListView(padding: EdgeInsets.zero, children: [
          Stack(children: [
            RoomStage(
                species: species,
                stage: stage,
                placements: c.state.placements,
                roomAsset: c.roomTheme.asset,
                activity: cat,
                bubble: _bubbleFor(cat),
                skyClock: c.clock,
                wall: c.state.wall,
                roomId: c.state.room),
            // 기록 중에도 음악을 바로 끌 수 있게.
            Positioned(
              left: 6,
              bottom: 6,
              child: IconButton(
                key: const Key('timerSoundToggle'),
                tooltip: c.state.focusMusicOn ? '활동 음악 끄기' : '활동 음악 켜기',
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xCCFFFBF2),
                  side: const BorderSide(color: inkColor, width: 2),
                ),
                // 기록 중 음악만 끄고 켠다(집 음악 설정은 그대로). 음악 전체가 꺼져 있으면 함께 켠다.
                onPressed: () async {
                  final on = !(c.state.focusMusicOn && c.state.musicOn);
                  await c.setMusic(focus: on, on: on ? true : null);
                },
                icon: Icon(c.state.focusMusicOn && c.state.musicOn ? Icons.music_note : Icons.music_off, size: 18, color: inkColor),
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
              CurrencyChip(icon: seedIcon, value: e.inMinutes, label: '지금 끝내면 받을 씨앗(대략)', prefix: '+'),
            ]),
          ),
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
                size: 260,
              ),
            ),
          ),
          if (e.inMinutes < Rules.minCreditedMinutes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${Rules.minCreditedMinutes}분부터 보상이 쌓여요',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => c.cancelActive(),
                  child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('기록 취소', maxLines: 1)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  key: const Key('stopButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD24A),
                    foregroundColor: inkColor,
                    side: const BorderSide(color: inkColor, width: 2),
                  ),
                  onPressed: _stop,
                  child: const Padding(padding: EdgeInsets.all(12), child: Text('끝내기', style: TextStyle(fontSize: 16))),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  String _bubbleFor(TaskCategory c) => switch (c) {
        TaskCategory.study => '집중 중… 방해 금지!',
        TaskCategory.exercise => '헉헉, 같이 달려요!',
        TaskCategory.hobby => '오늘도 즐겁게!',
        TaskCategory.life => '하나씩 해치우자!',
      };
}
