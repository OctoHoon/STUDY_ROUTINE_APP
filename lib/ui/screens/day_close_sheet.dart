import 'package:flutter/material.dart';

import '../../data/app_controller.dart';

/// 하루 마감: 오늘 기록을 돌아보고, 못 한 일은 스스로 피드백한다.
Future<void> showDayCloseSheet(BuildContext context, AppController c) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final today = c.todayKey;
      final rows = c.state.tasks.map((t) {
        final m = c.taskCreditedToday(t.id);
        return (t, m);
      }).toList();
      final undone = rows.where((r) => r.$2 < r.$1.targetMinutes).toList();
      final gave = c.state.feedbackDays.contains(today);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('오늘 하루', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('기록 ${c.creditedToday}분'),
          const SizedBox(height: 8),
          for (final (t, m) in rows)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Text(t.category.icon, style: const TextStyle(fontSize: 20)),
              title: Text(t.title),
              trailing: Text('$m / ${t.targetMinutes}분'),
            ),
          const SizedBox(height: 8),
          if (undone.isNotEmpty && !gave)
            OutlinedButton(
              onPressed: () async {
                await c.giveFeedbackToday();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('오늘은 다 못 했어요'),
            ),
          if (gave) Text('💬 ${c.mood.line}'),
        ]),
      );
    },
  );
}
