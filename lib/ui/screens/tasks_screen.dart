import 'package:flutter/material.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';

/// 오늘 할 일: 분류별 목표 시간과 재생 버튼.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key, required this.controller, this.pushed = false});
  final AppController controller;

  /// 집 화면의 "편집"으로 띄웠는지(위에 뒤로 가기 막대를 둔다).
  final bool pushed;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      backgroundColor: pushed ? null : Colors.transparent,
      appBar: pushed ? AppBar(title: const Text('할 일 편집')) : null,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addTask'),
        onPressed: () => _addTask(context),
        icon: const Icon(Icons.add),
        label: const Text('할 일 추가'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text('오늘 할 일', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('재생 버튼을 누르면 기록이 시작되고, 기록한 시간만큼 씨앗과 햇살을 받아요.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          if (c.state.tasks.isEmpty) const Text('할 일을 추가해 주세요.'),
          for (final t in c.state.tasks)
            Dismissible(
              key: ValueKey(t.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) => c.removeTask(t.id),
              child: _TaskCard(task: t, done: c.taskCreditedToday(t.id), onPlay: () {
                if (c.state.active != null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(const SnackBar(content: Text('지금 하는 기록을 먼저 끝내 주세요. 아래 막대를 누르면 돌아가요.')));
                  return;
                }
                SfxPlayer.play(Sfx.start);
                c.start(t.id);
                if (pushed) Navigator.of(context).pop(); // 기록 화면(집 탭)으로
              }),
            ),
        ],
      ),
    );
  }

  Future<void> _addTask(BuildContext context) async {
    final title = TextEditingController();
    var cat = TaskCategory.study;
    var minutes = 30;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('할 일 추가'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const Key('taskTitle'),
              controller: title,
              autofocus: true,
              decoration: const InputDecoration(labelText: '이름'),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
              for (final k in TaskCategory.values)
                ChoiceChip(
                  label: Text('${k.icon} ${k.label}'),
                  selected: cat == k,
                  onSelected: (_) => set(() => cat = k),
                ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              const Text('목표'),
              Expanded(
                child: Slider(
                  value: minutes.toDouble(),
                  min: 10,
                  max: 240,
                  divisions: 23,
                  label: '$minutes분',
                  onChanged: (v) => set(() => minutes = v.round()),
                ),
              ),
              Text('$minutes분'),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            FilledButton(
              key: const Key('saveTask'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('추가'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      await controller.addTask(title.text, cat, minutes);
    }
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.done, required this.onPlay});
  final TaskItem task;
  final int done;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final p = task.targetMinutes == 0 ? 0.0 : (done / task.targetMinutes).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Text(task.category.icon, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 4),
              Text('${task.category.label} · $done / ${task.targetMinutes}분${p >= 1 ? ' ✅' : ''}',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: p, minHeight: 6, borderRadius: BorderRadius.circular(4)),
            ]),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: Key('play-${task.id}'),
            onPressed: onPlay,
            iconSize: 32,
            style: IconButton.styleFrom(
              backgroundColor: categoryColors[task.category],
              foregroundColor: inkColor,
              side: const BorderSide(color: inkColor, width: 2),
            ),
            icon: const Icon(Icons.play_arrow),
          ),
        ]),
      ),
    );
  }
}
