import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/branch.dart';
import '../../domain/rules.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import 'evolve_scene.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';

/// 기록을 끝낸 직후의 보상 연출. 진화했으면 진화 장면을 먼저 보여 준다.
Future<void> showRewardDialog(
    BuildContext context, StopResult r, Species species, AppController c) async {
  if (r.evolved) {
    await showEvolveScene(context,
        species: species,
        from: r.stageBefore,
        to: r.stageAfter,
        name: c.state.petName ?? species.label,
        note: r.newBranch == null ? null : '그동안의 기록을 닮아 "${r.newBranch!.branchLabel}" 갈래로 자라기 시작했어요!');
    if (!context.mounted) return;
  }
  final lines = <String>[
    if (r.reward.creditedMinutes == 0)
      r.rawMinutes < Rules.minCreditedMinutes
          ? '${Rules.minCreditedMinutes}분 이상 기록하면 보상을 받아요.'
          : '오늘은 보상 한도(${Rules.dailyCapMinutes ~/ 60}시간)를 다 채웠어요. 기록은 남겨 둘게요.',
    if (r.reward.creditedMinutes > 0) '기록 ${r.reward.creditedMinutes}분',
    if (r.reward.goalBonusSeeds > 0)
      '목표 달성 보너스 씨앗 ${r.reward.goalBonusSeeds}${r.reward.goalBonusSunshine > 0 && !c.grownUp ? ' · 햇살 ${r.reward.goalBonusSunshine}' : ''}',
    if (r.longStep > 0) '한 걸음 더 자랐어요! 작은 변화 ${r.longStep}/${Species.longSteps} · 씨앗 ${Rules.longStepSeeds}',
    if (r.perfectDaySeeds > 0) '오늘 할 일 모두 달성! 완벽한 하루 씨앗 ${r.perfectDaySeeds}${c.grownUp ? '' : ' · 햇살 ${r.perfectDaySunshine}'}',
    if (r.attendanceSeeds > 0) '출석 도장 씨앗 ${r.attendanceSeeds}',
    if (r.streakSeeds > 0) '7일 연속 출석 씨앗 ${r.streakSeeds}',
    if (r.newBranch != null) '그동안의 기록을 닮아 "${r.newBranch!.branchLabel}" 갈래로 자라기 시작했어요!',
    if (r.welcomeBackSeeds > 0) '다시 와 줘서 고마워 선물 씨앗 ${r.welcomeBackSeeds}',
  ];
  SfxPlayer.play(r.reward.goalBonusSeeds > 0
          ? Sfx.goal
          : (r.reward.creditedMinutes > 0 ? Sfx.seed : Sfx.tap));
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('수고했어요!'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        PetSprite(species: species, stage: r.stageAfter, size: 120),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          CurrencyChip(icon: seedIcon, value: r.totalSeeds, label: '받은 씨앗'),
          const SizedBox(width: 8),
          if (!c.grownUp) CurrencyChip(icon: sunIcon, value: r.reward.sunshine, label: '받은 햇살'),
        ]),
        const SizedBox(height: 12),
        for (final l in lines) Text(l, textAlign: TextAlign.center),
      ]),
      actions: [
        FilledButton(
          key: const Key('rewardOk'),
          onPressed: () => Navigator.pop(ctx),
          child: const Text('좋아요'),
        ),
      ],
    ),
  );
}
