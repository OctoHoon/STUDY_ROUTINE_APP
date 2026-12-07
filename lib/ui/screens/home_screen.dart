import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/branch.dart';
import '../../domain/species.dart';
import '../widgets/currency.dart';
import '../widgets/pet_painter.dart';
import '../widgets/room_view.dart';
import 'day_close_sheet.dart';

/// 집 화면: 방 안의 캐릭터, 가훈 액자, 씨앗·햇살.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller, required this.onGoTasks});
  final AppController controller;
  final VoidCallback onGoTasks;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final st = c.state;
    final species = st.species!;
    final next = species.nextThreshold(st.sunshine);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${st.petName} · ${Species.stageNames[c.stage]}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge),
              if (st.branch != null)
                Text('${st.branch!.branchLabel} 갈래', style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
          CurrencyChip(icon: seedIcon, value: st.seeds, label: '씨앗'),
          const SizedBox(width: 8),
          CurrencyChip(icon: sunIcon, value: st.sunshine, label: '햇살'),
        ]),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: RoomPainter())),
              Positioned(
                left: w * 0.12,
                top: w * 0.20,
                child: MottoFrame(
                  text: st.goal!,
                  onTap: () => _editGoal(context),
                ),
              ),
              Positioned(
                left: w * 0.5 - w * 0.22,
                top: w * 0.42,
                child: PetView(
                  species: species,
                  stage: c.stage,
                  mood: c.mood,
                  size: w * 0.44,
                ),
              ),
            ]);
          }),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Text('💬 '),
              Expanded(child: Text(c.mood.line)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        _Gauge(
          label: next == null ? '완전체까지 다 자랐어요' : '다음 진화까지 ${next - st.sunshine} 햇살',
          value: species.progressFor(st.sunshine),
          color: const Color(0xFFFFC94D),
        ),
        const SizedBox(height: 8),
        _Gauge(label: '포만감 ${c.fullness}%', value: c.fullness / 100, color: const Color(0xFFF4A6B7)),
        const SizedBox(height: 8),
        Text('오늘 기록 ${c.creditedToday}분 · 연속 출석 ${c.streak}일',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: onGoTasks,
              icon: const Icon(Icons.play_arrow),
              label: const Text('할 일 시작하기'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => showDayCloseSheet(context, c),
            child: const Text('하루 마감'),
          ),
        ]),
      ],
    );
  }

  Future<void> _editGoal(BuildContext context) async {
    final t = TextEditingController(text: controller.state.goal);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('가훈 바꾸기'),
        content: TextField(controller: t, maxLength: 40, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(ctx, t.text), child: const Text('걸기')),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty) await controller.updateGoal(v);
  }
}

class _Gauge extends StatelessWidget {
  const _Gauge({required this.label, required this.value, required this.color});
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1),
          minHeight: 10,
          color: color,
          backgroundColor: color.withValues(alpha: 0.2),
        ),
      ),
    ]);
  }
}
