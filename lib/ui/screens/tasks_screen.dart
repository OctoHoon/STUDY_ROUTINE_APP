import 'dart:math' as math;

import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../widgets/check_toggle.dart';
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
      appBar: pushed ? AppBar(title: Text(tr('할 일 편집'))) : null,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addTask'),
        onPressed: () => _editTask(context, null),
        icon: const Icon(Icons.add),
        label: Text(tr('할 일 추가')),
      ),
      body: ReorderableListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        buildDefaultDragHandles: false,
        onReorder: (from, to) => c.moveTask(from, to > from ? to - 1 : to),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            keepWords(tr('누르면 고치기 · 꾹 눌러 끌면 순서 바꾸기 · 왼쪽으로 밀면 지우기')),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (c.state.tasks.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text(tr('아직 할 일이 없어요.\n아래 버튼으로 첫 할 일을 만들어 보세요.'), textAlign: TextAlign.center),
            ),
        ]),
        children: [
          for (final (i, t) in c.state.tasks.indexed)
            ReorderableDelayedDragStartListener(
              key: ValueKey('drag-${t.id}'),
              index: i,
              child: Dismissible(
              key: ValueKey(t.id),
              direction: c.state.active?.taskId == t.id ? DismissDirection.none : DismissDirection.endToStart,
              confirmDismiss: (_) => _confirmDelete(context, t),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: const Color(0xFFFFD9D4), borderRadius: BorderRadius.circular(14)),
                child: Text(tr('지우기'), style: TextStyle(color: Color(0xFFC0392B), fontWeight: FontWeight.w700)),
              ),
              onDismissed: (_) => c.removeTask(t.id),
              child: _TaskCard(
                task: t,
                done: c.taskCreditedToday(t.id),
                checked: c.checkedToday(t.id),
                onEdit: () => _editTask(context, t),
                onPlay: () {
                  if (t.check) {
                    toggleTaskCheck(context, c, t);
                    return;
                  }
                  if (c.state.active != null) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(keepWords(
                            tr('지금 하는 기록을 먼저 끝내 주세요. 아래 막대를 누르면 돌아가요.')),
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
            ),
        ],
      ),
    );
  }

  /// 첫 화면의 '직접 만들기'도 같은 추가 시트를 쓴다.
  Future<void> addNew(BuildContext context) => _editTask(context, null);

  Future<bool> _confirmDelete(BuildContext context, TaskItem t) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(keepWords(tr('"{p0}"{p1} 지울까요? 지난 기록은 남아요.', {'p0': t.title, 'p1': josa(t.title, '을')}))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('아니요'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('지우기'))),
        ],
      ),
    );
    return sure == true;
  }

  /// 할 일 추가([t] 없음) 또는 고치기(카드를 누름: 이름·분류·목표, 지우기). 아래에서 올라오는 시트.
  Future<void> _editTask(BuildContext context, TaskItem? t) async {
    final title = TextEditingController(text: t?.title ?? '');
    var cat = t?.category ?? TaskCategory.study;
    var check = t?.check ?? false;
    var minutes = t == null || t.check ? 30 : t.targetMinutes.clamp(10, 240);
    var days = t?.days ?? TaskItem.everyDay;
    final ok = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFAF2),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: inkColor, width: 2),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                      width: 40, height: 5, decoration: BoxDecoration(color: const Color(0xFFD8CCB4), borderRadius: BorderRadius.circular(3))),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Text(t == null ? tr('할 일 추가') : tr('할 일 고치기'),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: inkColor)),
                  ),
                  if (t != null)
                    TextButton(
                      key: const Key('deleteTask'),
                      onPressed: controller.state.active?.taskId == t.id ? null : () => Navigator.pop(ctx, 'delete'),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFC0392B)),
                      child: Text(tr('지우기')),
                    ),
                ]),
                // 지금까지 쌓은 시간(고칠 때만): 조금씩 쌓인 게 보이면 힘이 난다.
                if (t != null)
                  if (controller.checkTotal(t.id) case final d when t.check && d > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(tr('지금까지 {p0}일 체크했어요', {'p0': d}),
                          key: const Key('checkTotal'),
                          style: const TextStyle(fontSize: 13, color: Color(0xFF2F7A38), fontWeight: FontWeight.w700)),
                    )
                  else if (controller.taskTotal(t.id) case (final m, final d) when m > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        tr('지금까지 모두 {p0} · {p1}일', {'p0': m < 60 ? tr('{p0}분', {'p0': m}) : tr('{p0}시간{p1}', {'p0': m ~/ 60, 'p1': m % 60 == 0 ? '' : tr(' {p0}분', {'p0': m % 60})}), 'p1': d}),
                        key: const Key('taskTotal'),
                        style: const TextStyle(fontSize: 13, color: Color(0xFF2F7A38), fontWeight: FontWeight.w700),
                      ),
                    ),
                const SizedBox(height: 8),
                _Label(tr('이름')),
                TextField(
                  key: const Key('taskTitle'),
                  controller: title,
                  autofocus: t == null,
                  onChanged: (_) => set(() {}),
                  maxLength: Rules.maxTaskTitleChars,
                  decoration: InputDecoration(
                    hintText: tr('예: {p0}', {'p0': _hints[cat]}),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                _Label(tr('분류')),
                LayoutBuilder(builder: (ctx, box) => GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    // 글자를 키우면 칸도 두 줄 글 높이만큼 커진다.
                    mainAxisExtent: math.max((box.maxWidth - 8) / 2 / 2.6, 18 + MediaQuery.textScalerOf(ctx).scale(26) * 1.5),
                  ),
                  children: [
                    for (final k in TaskCategory.values)
                      _CategoryButton(cat: k, selected: cat == k, onTap: () => set(() => cat = k)),
                  ],
                )),
                const SizedBox(height: 4),
                _Label(tr('끝내는 방법')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final k in const [false, true])
                    ChoiceChip(
                      key: Key(k ? 'modeCheck' : 'modeTime'),
                      avatar: Icon(k ? Icons.check_box_outlined : Icons.timer_outlined, size: 18, color: inkColor),
                      showCheckmark: false,
                      label: Text(k ? tr('체크만 하기') : tr('시간 재기')),
                      selected: check == k,
                      // 지금 시간을 재고 있는 할 일은 바꿀 수 없다.
                      onSelected: t != null && controller.state.active?.taskId == t.id ? null : (_) => set(() => check = k),
                    ),
                ]),
                if (check)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(keepWords(tr('약 먹기처럼 하루 한 번 눌러서 끝내요. 씨앗과 햇살은 시간을 잰 기록에만 쌓여요.')),
                        key: const Key('checkNote'), style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                  ),
                if (!check) ...[
                _Label(tr('하루 목표')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final m in const [15, 30, 60, 90, 120])
                    ChoiceChip(
                      label: Text(m < 60 ? tr('{p0}분', {'p0': m}) : tr('{p0}시간{p1}', {'p0': m ~/ 60, 'p1': m % 60 == 0 ? '' : tr(' {p0}분', {'p0': m % 60})})),
                      selected: minutes == m,
                      onSelected: (_) => set(() => minutes = m),
                    ),
                ]),
                Row(children: [
                  Expanded(
                    child: Slider(
                      value: minutes.toDouble(),
                      min: 10,
                      max: 240,
                      divisions: 46,
                      activeColor: categoryColors[cat],
                      onChanged: (v) => set(() => minutes = v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 62,
                    child: Text(tr('{p0}분', {'p0': minutes}),
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: inkColor)),
                  ),
                ]),
                ],
                _Label(tr('하는 요일')),
                Row(children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Semantics(button: true, selected: days & (1 << i) != 0, child: GestureDetector(
                          key: Key('taskDay-$i'),
                          onTap: () => set(() {
                            final nd = days ^ (1 << i);
                            if (nd != 0) days = nd; // 하루는 남긴다
                          }),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: days & (1 << i) != 0 ? categoryColors[cat] : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: inkColor, width: 1.5),
                            ),
                            child: Text(tr('월화수목금토일')[i],
                                style: TextStyle(fontWeight: FontWeight.w700, color: days & (1 << i) != 0 ? Colors.white : inkColor)),
                          ),
                        )),
                      ),
                    ),
                ]),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(days == TaskItem.everyDay ? tr('매일 해요') : tr('고른 요일에만 홈에 나오고, 그날 목표에 들어가요'),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('saveTask'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: const Color(0xFFFFD24A),
                    foregroundColor: inkColor,
                    side: const BorderSide(color: inkColor, width: 2),
                  ),
                  // 이름이 비면 저장할 수 없다(누르면 말없이 사라지던 것).
                  onPressed: title.text.trim().isEmpty ? null : () => Navigator.pop(ctx, 'save'),
                  child: Text(t == null ? tr('추가하기') : tr('저장하기'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // 바깥을 눌러 닫은 것(null)은 그만두기다. 지우기 확인은 '지우기'를 눌렀을 때만 묻는다.
    if (t != null && ok == 'delete') {
      if (!context.mounted) return;
      if (await _confirmDelete(context, t)) await controller.removeTask(t.id);
      return;
    }
    if (ok != 'save' || title.text.trim().isEmpty) return;
    if (t == null) {
      await controller.addTask(title.text, cat, minutes, days: days, check: check);
    } else {
      await controller.updateTask(
        t.id,
        title: title.text,
        category: cat,
        targetMinutes: check ? 0 : minutes,
        days: days,
        check: check,
      );
    }
  }
}

Map<TaskCategory, String> get _hints => {
  TaskCategory.study: tr('영어 단어 외우기'),
  TaskCategory.exercise: tr('저녁 스트레칭'),
  TaskCategory.hobby: tr('기타 연습'),
  TaskCategory.life: tr('방 정리'),
};

/// 분류마다 어떤 일을 넣으면 되는지 예시(분류 = 펫 동작·가구·성장 갈래와 이어짐).
// 언어를 바꾸면 따라 바뀌게 부를 때마다 만든다.
Map<TaskCategory, String> get _examples => {
  TaskCategory.study: tr('공부, 독서, 강의, 자격증'),
  TaskCategory.exercise: tr('헬스, 달리기, 스트레칭, 요가'),
  TaskCategory.hobby: tr('그림, 악기, 글쓰기, 만들기'),
  TaskCategory.life: tr('집안일, 명상, 일기, 정리'),
};

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF6F6152))),
      );
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({required this.cat, required this.selected, required this.onTap});
  final TaskCategory cat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final col = categoryColors[cat]!;
    return Semantics(button: true, selected: selected, child: GestureDetector(
      key: Key('cat-${cat.name}'),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Color.lerp(col, Colors.white, 0.55) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? inkColor : const Color(0xFFE2D6BE), width: 2),
        ),
        child: Row(children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: col, shape: BoxShape.circle, border: Border.all(color: inkColor, width: 1.5))),
          const SizedBox(width: 8),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(cat.label, maxLines: 1, style: TextStyle(fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: inkColor))),
              Text(_examples[cat]!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
            ]),
          ),
        ]),
      ),
    ));
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.done,
    required this.checked,
    required this.onPlay,
    required this.onEdit,
  });
  final TaskItem task;
  final int done;
  final bool checked;
  final VoidCallback onPlay;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = task.check ? (checked ? 1.0 : 0.0) : task.targetMinutes == 0
        ? 0.0
        : (done / task.targetMinutes).clamp(0.0, 1.0);
    final col = categoryColors[task.category]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: inkColor, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('edit-${task.id}'),
          onTap: onEdit,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // 분류 색 띠(아이콘 대신)
              Container(width: 8, color: col),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: inkColor)),
                    const SizedBox(height: 3),
                    Text(
                      task.check
                          ? [task.category.label, if (task.days != TaskItem.everyDay) daysLabel(task.days), checked ? tr('오늘 했어요') : tr('체크만 하기')].join(' · ')
                          : tr('{p0}{p1} · {p2} / {p3}{p4}', {'p0': task.category.label, 'p1': task.days == TaskItem.everyDay ? '' : ' · ${daysLabel(task.days)}', 'p2': fmtHm(done), 'p3': fmtHm(task.targetMinutes), 'p4': p >= 1 ? tr(' · 달성!') : ''}),
                      style: TextStyle(fontSize: 12, color: p >= 1 ? const Color(0xFF2F7A38) : const Color(0xFF6F6152)),
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: p, minHeight: 7, color: col, backgroundColor: const Color(0xFFF1E9D8)),
                    ),
                  ]),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: task.check
                      ? IconButton(
                          key: Key('check-${task.id}'),
                          tooltip: checked ? tr('체크 풀기') : tr('체크하기'),
                          onPressed: onPlay,
                          icon: CheckMark(done: checked, color: col, size: 36),
                        )
                      : IconButton.filled(
                    key: Key('play-${task.id}'),
                    tooltip: tr('기록 시작'),
                    onPressed: onPlay,
                    iconSize: 30,
                    style: IconButton.styleFrom(
                      backgroundColor: col,
                      foregroundColor: inkColor,
                      side: const BorderSide(color: inkColor, width: 2),
                    ),
                    icon: const Icon(Icons.play_arrow),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// '월·수·금', '평일', '주말' 같은 요일 글자.
String daysLabel(int days) {
  if (days == 31) return tr('평일');
  if (days == 96) return tr('주말');
  return [for (var i = 0; i < 7; i++) if (days & (1 << i) != 0) tr('월화수목금토일')[i]].join('·');
}
