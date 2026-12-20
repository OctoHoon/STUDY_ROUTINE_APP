import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../screens/reward_dialog.dart';
import '../sfx.dart';

/// 목표보다 일찍 끝났을 때 '다 했어요'로 오늘 달성 처리(12-20 사용자 요청).
/// 목표의 절반 이상 기록했으면 목표 보너스도 준다.
Future<void> confirmDoneEarly(BuildContext context, AppController c, TaskItem t) async {
  final done = c.taskCreditedToday(t.id) + (c.state.active?.taskId == t.id ? c.activeElapsed.inMinutes : 0);
  final half = (t.targetMinutes * Rules.earlyDoneMinShare).ceil();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('${t.title} 다 했어요?'),
      content: Text(
        '목표 ${t.targetMinutes}분 중 $done분 했어요.\n오늘은 이 할 일을 달성한 걸로 할게요.\n'
        '${done >= half ? '절반 넘게 했으니 목표 보너스도 받아요!' : '$half분 넘게 하면 목표 보너스도 받을 수 있어요.'}',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('더 할래요')),
        FilledButton(key: const Key('confirmDoneEarly'), onPressed: () => Navigator.pop(ctx, true), child: const Text('다 했어요')),
      ],
    ),
  );
  if (ok != true) return;
  final species = c.state.species;
  final r = await c.markDoneEarly(t.id);
  if (r == null || !context.mounted) return;
  SfxPlayer.play(Sfx.goal);
  if (r.stopped case final s? when species != null) await showRewardDialog(context, s, species, c);
  if (!context.mounted) return;
  final parts = [
    if (r.bonusSeeds > 0) '목표 보너스 씨앗 ${r.bonusSeeds}',
    if (r.perfectDaySeeds > 0) '완벽한 하루 씨앗 ${r.perfectDaySeeds}',
  ];
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text('${t.title} 오늘 달성!${parts.isEmpty ? '' : ' ${parts.join(' · ')}'}'),
  ));
}
