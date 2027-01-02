import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/species.dart';
import '../reminder.dart';
import '../sfx.dart';
import '../steady.dart';
import 'evolve_scene.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';

/// 기록을 끝낸 직후의 보상 연출. 진화했으면 진화 장면을 먼저 보여 준다.
Future<void> showRewardDialog(
    BuildContext context, StopResult r, Species species, AppController c) async {
  context = steadyContext(context); // 진화 장면을 보는 사이 부른 화면이 사라져도 보상은 보여 준다
  if (r.evolved) {
    await showEvolveScene(context,
        species: species,
        from: r.stageBefore,
        to: r.stageAfter,
        name: c.state.petName ?? species.defaultPetName,
      );
    if (!context.mounted) return;
  }
  final lines = <String>[
    if (r.reward.creditedMinutes == 0)
      r.rawMinutes < Rules.minCreditedMinutes
          ? tr('{p0}분 이상 기록하면 보상을 받아요.', {'p0': Rules.minCreditedMinutes})
          : tr('오늘은 보상 한도({p0}시간)를 다 채웠어요. 기록은 남겨 둘게요.', {'p0': Rules.dailyCapMinutes ~/ 60}),
    if (r.reward.creditedMinutes > 0) tr('기록 {p0}', {'p0': fmtHm(r.reward.creditedMinutes)}),
    if (r.reward.goalBonusSeeds > 0)
      tr('목표 달성 보너스 씨앗 {p0}{p1}', {'p0': r.reward.goalBonusSeeds, 'p1': r.reward.goalBonusSunshine > 0 && !c.grownUp ? tr(' · 햇살 {p0}', {'p0': r.reward.goalBonusSunshine}) : ''}),
    if (r.reward.sunshineSlowed && !c.grownUp) tr('오래 해서 햇살은 조금씩 쌓여요'),
    if (r.longStep > 0) tr('한 걸음 더 자랐어요! 작은 변화 {p0}/{p1} · 씨앗 {p2}', {'p0': r.longStep, 'p1': Species.longSteps, 'p2': Rules.longStepSeeds}),
    if (c.perfectReadyToday case (final seeds, _) when r.reward.creditedMinutes > 0)
      tr('오늘 할 일 모두 달성!\n하루 마감 때 씨앗 {p0}개를 더 받아요', {'p0': seeds}),
    if (r.attendanceSeeds > 0) tr('출석 도장 씨앗 {p0}', {'p0': r.attendanceSeeds}),
    if (r.streakSeeds > 0) tr('7일 연속 출석 씨앗 {p0}', {'p0': r.streakSeeds}),
    if (r.welcomeBackSeeds > 0) tr('다시 와 줘서 고마워 선물 씨앗 {p0}', {'p0': r.welcomeBackSeeds}),
  ];
  SfxPlayer.play(r.reward.goalBonusSeeds > 0
          ? Sfx.goal
          : (r.reward.creditedMinutes > 0 ? Sfx.seed : Sfx.tap));
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(tr('수고했어요!')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        PetMotion(species: species, stage: r.stageAfter, size: 120),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
          CurrencyChip(icon: seedIcon, value: r.totalSeeds, label: tr('받은 씨앗')),
          if (!c.grownUp) CurrencyChip(icon: sunIcon, value: r.reward.sunshine, label: tr('받은 햇살')),
        ]),
        const SizedBox(height: 12),
        for (final l in lines) Text(l, textAlign: TextAlign.center),
      ]),
      actions: [
        FilledButton(
          key: const Key('rewardOk'),
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('좋아요')),
        ),
      ],
    ),
  );
  // 첫 기록을 마치면 한 번 알림을 허용할지 묻는다.
  Reminder.askOnce();
}
