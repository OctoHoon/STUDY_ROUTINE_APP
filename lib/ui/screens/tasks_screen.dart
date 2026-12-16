import 'package:flutter/material.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';

/// 오늘 할 일: 분류별 목표 시간과 재생 버튼.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key, required this.controller, this.pushed = false});
  final AppController controller;

  /// 집 화면의 "편집"으로 띄웠는지(위에 뒤로 가기 막대를 둔다).
  final bool pushed;

  // 집에서 '편집'으로 띄우면 위 화면이 다시 그려지지 않으므로 스스로 바뀜을 듣는다.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final c = controller;
    return Scaffold(
      backgroundColor: pushed ? null : Colors.transparent,
      appBar: pushed ? AppBar(title: const Text('할 일 편집')) : null,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addTask'),
        onPressed: () => _editTask(context, null),
        icon: const Icon(Icons.add),
        label: const Text('할 일 추가'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text('오늘 할 일', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            '재생 버튼을 누르면 기록이 시작돼요. 카드를 누르면 이름·목표 시간을 고치거나 지울 수 있어요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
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
              child: _TaskCard(
                task: t,
                done: c.taskCreditedToday(t.id),
                onEdit: () => _editTask(context, t),
                onPlay: () {
                  if (c.state.active != null) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text(
                            '지금 하는 기록을 먼저 끝내 주세요. 아래 막대를 누르면 돌아가요.',
                          ),
                        ),
                      );
                    return;
                  }
                  SfxPlayer.play(Sfx.bellStart); // 학교 종 딩동댕동
                  c.start(t.id);
                  if (pushed) Navigator.of(context).pop(); // 기록 화면(집 탭)으로
                },
              ),
            ),
        ],
      ),
    );
  }

  /// 할 일 추가([t] 없음) 또는 고치기(카드를 누름: 이름·분류·목표, 지우기).
  Future<void> _editTask(BuildContext context, TaskItem? t) async {
    final title = TextEditingController(text: t?.title ?? '');
    var cat = t?.category ?? TaskCategory.study;
    var minutes = (t?.targetMinutes ?? 30).clamp(10, 240);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(t == null ? '할 일 추가' : '할 일 고치기'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('taskTitle'),
                controller: title,
                autofocus: true,
                maxLength: Rules.maxTaskTitleChars,
                decoration: const InputDecoration(labelText: '이름'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final k in TaskCategory.values)
                    ChoiceChip(
                      label: Text('${k.icon} ${k.label}'),
                      selected: cat == k,
                      onSelected: (_) => set(() => cat = k),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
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
                ],
              ),
            ],
          ),
          actions: [
            if (t != null)
              TextButton(
                key: const Key('deleteTask'),
                onPressed: controller.state.active?.taskId == t.id
                    ? null
                    : () => Navigator.pop(ctx, null),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFD9534F),
                ),
                child: const Text('지우기'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소'),
            ),
            FilledButton(
              key: const Key('saveTask'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t == null ? '추가' : '저장'),
            ),
          ],
        ),
      ),
    );
    if (t != null && ok == null && context.mounted) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text('"${t.title}"을(를) 지울까요? 지난 기록은 남아요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('아니요'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('지우기'),
            ),
          ],
        ),
      );
      if (sure == true) await controller.removeTask(t.id);
      return;
    }
    if (ok != true || title.text.trim().isEmpty) return;
    if (t == null) {
      await controller.addTask(title.text, cat, minutes);
    } else {
      await controller.updateTask(
        t.id,
        title: title.text,
        category: cat,
        targetMinutes: minutes,
      );
    }
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.done,
    required this.onPlay,
    required this.onEdit,
  });
  final TaskItem task;
  final int done;
  final VoidCallback onPlay;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = task.targetMinutes == 0
        ? 0.0
        : (done / task.targetMinutes).clamp(0.0, 1.0);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('edit-${task.id}'),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Text(task.category.icon, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${task.category.label} · $done / ${task.targetMinutes}분${p >= 1 ? ' ✅' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: p,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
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
            ],
          ),
        ),
      ),
    );
  }
}
