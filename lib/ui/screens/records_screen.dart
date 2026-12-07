import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';

/// 기록: 이번 달 출석 도장, 휴가 지정, 최근 7일 분류별 시간.
class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.clock();
    final first = DateTime(now.year, now.month, 1);
    final days = DateUtils.getDaysInMonth(now.year, now.month);
    final lead = first.weekday % 7; // 일요일 시작
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(DateFormat.yMMMM('ko').format(now), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('날짜를 길게 누르면 휴가로 지정해요 (이번 달 ${c.vacationsUsedInMonth(now)}/${Rules.vacationDaysPerMonth}일)',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final w in ['일', '월', '화', '수', '목', '금', '토'])
              Center(child: Text(w, style: Theme.of(context).textTheme.bodySmall)),
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= days; d++) _dayCell(context, c, DateTime(now.year, now.month, d)),
          ],
        ),
        const SizedBox(height: 24),
        Text('최근 7일', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (var i = 6; i >= 0; i--) _weekRow(context, c, now.subtract(Duration(days: i))),
      ],
    );
  }

  Widget _dayCell(BuildContext context, AppController c, DateTime d) {
    final k = dayKey(d);
    final stamped = c.state.stamps.contains(k);
    final vacation = c.state.vacations.contains(k);
    final isToday = k == c.todayKey;
    return GestureDetector(
      onLongPress: () async {
        final ok = await c.toggleVacation(d);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('이번 달 휴가를 다 썼어요.')),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: stamped
              ? const Color(0xFFD8F0D2)
              : vacation
                  ? const Color(0xFFE3EEFF)
                  : null,
          border: isToday ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(stamped ? '🌱' : vacation ? '🏖️' : '${d.day}'),
        ),
      ),
    );
  }

  Widget _weekRow(BuildContext context, AppController c, DateTime d) {
    final k = dayKey(d);
    final byCat = <TaskCategory, int>{};
    for (final s in c.sessionsOn(k)) {
      final cat = c.taskById(s.taskId)?.category ?? TaskCategory.life;
      byCat[cat] = (byCat[cat] ?? 0) + s.creditedMinutes;
    }
    final total = byCat.values.fold(0, (a, b) => a + b);
    const maxMin = 300.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 56, child: Text(DateFormat('M/d E', 'ko').format(d), style: const TextStyle(fontSize: 12))),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            return Row(children: [
              for (final cat in TaskCategory.values)
                if ((byCat[cat] ?? 0) > 0)
                  Container(
                    width: box.maxWidth * ((byCat[cat]! / maxMin).clamp(0.0, 1.0)),
                    height: 14,
                    color: _catColor(cat),
                  ),
            ]);
          }),
        ),
        SizedBox(width: 48, child: Text('$total분', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
      ]),
    );
  }

  Color _catColor(TaskCategory c) => switch (c) {
        TaskCategory.study => const Color(0xFF6C9BD2),
        TaskCategory.exercise => const Color(0xFFE85D75),
        TaskCategory.hobby => const Color(0xFFFFB347),
        TaskCategory.life => const Color(0xFF7BC47F),
      };
}
