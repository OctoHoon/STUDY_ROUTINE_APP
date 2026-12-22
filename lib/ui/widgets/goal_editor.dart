import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../screens/goal_achieved.dart';

/// 다짐 바꾸기 · 이뤘어요(거실 다짐 액자, 명예의 전당 카드에서 연다).
Future<void> showGoalEditor(BuildContext context, AppController controller) async {
  final t = TextEditingController(text: controller.state.goal);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('지금 다짐')),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 이뤘을 때 누를 단추를 크게(예전엔 작은 글자 단추라 잘 안 보였다).
        if ((controller.state.goal ?? '').trim().isNotEmpty) ...[
        FilledButton.icon(
          key: const Key('goalDone'),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFFD54A), foregroundColor: const Color(0xFF3A2A10)),
          onPressed: () => Navigator.pop(ctx, '\u0000done'),
          icon: const Icon(Icons.emoji_events_outlined),
          label: Text(tr('이뤘어요!')),
        ),
        const SizedBox(height: 16),
        ],
        Text(tr('다짐 바꾸기'), style: TextStyle(fontSize: 13, color: Color(0xFF8A7A6A))),
        TextField(controller: t, maxLength: Rules.maxGoalChars),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('취소')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, t.text),
          child: Text(tr('바꿔 걸기')),
        ),
      ],
    ),
  );
  if (v == '\u0000done') {
    final goal = controller.state.goal ?? '';
    await controller.achieveGoal();
    if (!context.mounted) return;
    await showGoalAchieved(context, goal);
    if (!context.mounted) return;
    final t2 = TextEditingController();
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('새 다짐을 걸까요?')),
        content: TextField(
          controller: t2,
          maxLength: Rules.maxGoalChars,
          autofocus: true,
          decoration: InputDecoration(hintText: tr('다음 다짐')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('나중에'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, t2.text), child: Text(tr('걸기'))),
        ],
      ),
    );
    if (next != null && next.trim().isNotEmpty) await controller.updateGoal(next);
    return;
  }
  if (v != null && v.trim().isNotEmpty) await controller.updateGoal(v);
}
