import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../screens/evolve_scene.dart';
import '../screens/reward_dialog.dart';
import '../sfx.dart';
import '../steady.dart';

/// 목표보다 일찍 끝났을 때 '다 했어요'로 오늘 달성 처리(12-20 사용자 요청).
/// 목표 보너스는 달성과 똑같이, 5분 이상 기록했을 때 준다(12-24 사용자).
Future<void> confirmDoneEarly(BuildContext context, AppController c, TaskItem t) async {
  context = steadyContext(context); // 기록 화면에서 누르면 끝난 뒤 그 화면은 사라진다
  final done = c.taskCreditedToday(t.id) + (c.state.active?.taskId == t.id ? c.activeElapsed.inMinutes : 0);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('{p0} 다 했어요?', {'p0': t.title})),
      content: Text(keepWords(
        done >= Rules.minCreditedMinutes
                ? tr('목표 {p0}분 중 {p1}분 했어요.\n오늘은 이 할 일을 달성한 걸로 할게요.\n일찍 끝내도 보너스는 똑같이 받아요.', {'p0': t.targetMinutes, 'p1': done})
                : tr('목표 {p0}분 중 {p1}분 했어요.\n오늘은 이 할 일을 달성한 걸로 할게요.\n{p2}분 이상 기록하면 보너스를 받아요.', {'p0': t.targetMinutes, 'p1': done, 'p2': Rules.minCreditedMinutes}),
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('더 할래요'))),
        FilledButton(key: const Key('confirmDoneEarly'), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('다 했어요'))),
      ],
    ),
  );
  if (ok != true) return;
  final species = c.state.species, before = c.stage;
  final r = await c.markDoneEarly(t.id);
  if (r == null || !context.mounted) return;
  SfxPlayer.play(Sfx.goal);
  if (r.stopped case final s? when species != null) await showRewardDialog(context, s, species, c);
  if (!context.mounted) return;
  // 보너스 햇살로 자랐으면 진화 장면을 보여 준다(말없이 모습만 바뀌던 것, 1-2 점검).
  final from = r.stopped?.stageAfter ?? before;
  if (species != null && c.stage > from) {
    await showEvolveScene(context, species: species, from: from, to: c.stage, name: c.state.petName ?? species.defaultPetName);
    if (!context.mounted) return;
  }
  final parts = [
    if (r.bonusSeeds > 0) tr('목표 보너스 씨앗 {p0}', {'p0': r.bonusSeeds}),
    if (c.perfectReadyToday case (final s, _)) tr('모두 달성! 하루 마감 때 씨앗 {p0} 더 받아요', {'p0': s}),
  ];
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text(tr('{p0} 오늘 달성!{p1}', {'p0': t.title, 'p1': parts.isEmpty ? '' : ' ${parts.join(' · ')}'})),
  ));
}
