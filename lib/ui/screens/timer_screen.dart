import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../widgets/pet_painter.dart';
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
    final e = c.activeElapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    final clock = '${two(e.inHours)}:${two(e.inMinutes % 60)}:${two(e.inSeconds % 60)}';
    final species = c.state.species!;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4E0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text('${task?.category.icon ?? ''} ${task?.title ?? '기록 중'}',
                style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            PetView(
              species: species,
              stage: species.stageFor(c.state.sunshine),
              mood: c.mood,
              activity: task?.category,
              size: 220,
            ),
            const SizedBox(height: 16),
            Text(clock,
                key: const Key('clock'),
                style: Theme.of(context)
                    .textTheme
                    .displayMedium
                    ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            const SizedBox(height: 8),
            Text(
              e.inMinutes < Rules.minCreditedMinutes
                  ? '${Rules.minCreditedMinutes}분부터 보상을 받아요'
                  : '지금 끝내면 씨앗 약 ${e.inMinutes}개',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Spacer(),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => c.cancelActive(),
                  child: const Text('기록 취소'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const Key('stopButton'),
                  onPressed: _stop,
                  icon: const Icon(Icons.stop),
                  label: const Padding(padding: EdgeInsets.all(12), child: Text('끝내기')),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
