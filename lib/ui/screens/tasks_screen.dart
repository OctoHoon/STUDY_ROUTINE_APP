import 'dart:math' as math;

import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../sfx.dart';
import '../../data/app_controller.dart';
import '../../domain/rules.dart';
import '../../domain/models.dart';
import '../widgets/check_toggle.dart';
import '../widgets/fit_text.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
import '../widgets/task_calendar.dart';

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
      body: _DragGuard(builder: (drag) => ReorderableListView(
        onReorderStart: (_) => drag.dragging = true,
        onReorderEnd: (_) => drag.dropped(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        buildDefaultDragHandles: false,
        onReorder: (from, to) => c.moveTask(from, to > from ? to - 1 : to),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // 할 일을 늘리고 줄일 때 오늘 얼마나 벅찬지 바로 보이게.
          if (c.state.tasks.isNotEmpty) ...[
            Text(
              c.tasksToday.isEmpty ? tr('오늘은 할 일이 없는 날이에요') : [
                tr('오늘 할 일 {p0}개', {'p0': c.tasksToday.length}),
                if (c.tasksToday.any((t) => t.targetMinutes > 0)) tr('모두 {p0}', {'p0': fmtHm(c.todayGoalMinutes)}),
              ].join(' · '),
              key: const Key('tasksSummary'),
              style: const TextStyle(fontSize: 14, color: inkColor, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
          ] else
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
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: const Color(0xFFFFD9D4), borderRadius: BorderRadius.circular(14)),
                child: Text(tr('지우기'), style: TextStyle(color: Color(0xFFC0392B), fontWeight: FontWeight.w700)),
              ),
              // 손을 떼고 나서 바로 지운다. 다른 할 일을 잡고 있는 사이에 목록이 줄면 끌기가 깨진다(1-2 점검).
              resizeDuration: null,
              confirmDismiss: (_) => drag.settled(),
              onDismissed: (_) => _remove(context, t),
              child: _TaskCard(
                task: t,
                done: c.taskCreditedToday(t.id),
                resting: !c.tasksToday.contains(t),
                dragIndex: c.state.tasks.length > 1 ? i : null,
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
      )),
    );
  }

  /// 첫 화면의 '직접 만들기'도 같은 추가 시트를 쓴다.
  Future<void> addNew(BuildContext context) => _editTask(context, null);

  /// 지우고 잠깐 되돌릴 수 있게 한다(묻는 창 대신). 지난 기록은 그대로 남는다.
  Future<void> _remove(BuildContext context, TaskItem t) async {
    final at = controller.state.tasks.indexOf(t);
    if (at < 0) return;
    final bar = ScaffoldMessenger.of(context);
    await controller.removeTask(t.id);
    bar
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        persist: false,
        duration: const Duration(seconds: 6),
        content: Text(keepWords(tr('"{p0}"{p1} 지웠어요.', {'p0': t.title, 'p1': josa(t.title, '을')}))),
        action: SnackBarAction(
          label: tr('undo::되돌리기'),
          textColor: const Color(0xFFFFD24A),
          onPressed: () => controller.restoreTask(t, at),
        ),
      ));
  }

  /// 할 일 추가([t] 없음) 또는 고치기(카드를 누름: 이름·분류·목표, 지우기). 아래에서 올라오는 시트.
  Future<void> _editTask(BuildContext context, TaskItem? t) async {
    final title = TextEditingController(text: t?.title ?? '');
    var cat = t?.category ?? TaskCategory.study;
    var check = t?.check ?? false;
    var minutes = t == null || t.check ? 30 : t.targetMinutes.clamp(10, 240);
    final first = minutes;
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
          // 저장 단추는 늘 아래에 붙어 있다(자판이 올라오면 밀어 내려야 보이던 것).
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(child: SingleChildScrollView(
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
                // 누르면 그 할 일만의 달력이 열린다.
                if (t != null)
                  if (_totalLine(t) case final line?)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        key: Key(t.check ? 'checkTotal' : 'taskTotal'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => showTaskCalendar(ctx, controller, t.title, t.category),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(child: Text(line, style: const TextStyle(fontSize: 13, color: Color(0xFF2F7A38), fontWeight: FontWeight.w700))),
                            const Icon(Icons.chevron_right, size: 18, color: Color(0xFF2F7A38)),
                          ]),
                        ),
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
                    width: 84,
                    child: Text(fmtHm(minutes), key: const Key('taskMinutes'),
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: inkColor)),
                  ),
                ]),
                ],
                _Label(tr('하는 요일')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (v, name) in [(TaskItem.everyDay, tr('매일')), (31, tr('평일')), (96, tr('주말'))])
                    ChoiceChip(
                      key: Key('daysPreset-$v'),
                      label: Text(name),
                      selected: days == v,
                      onSelected: (_) => set(() => days = v),
                    ),
                ]),
                const SizedBox(height: 8),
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
                if (days != TaskItem.everyDay) Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(tr('고른 요일에만 홈에 나오고, 그날 목표에 들어가요'),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
                ),
              ],
            ),
            )),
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
          ]),
        ),
      ),
    );
    // 바깥을 눌러 닫은 것(null)은 그만두기다. 지우기 확인은 '지우기'를 눌렀을 때만 묻는다.
    if (t != null && ok == 'delete') {
      if (!context.mounted) return;
      await _remove(context, t);
      return;
    }
    final name = title.text.trim();
    if (name.isEmpty) return;
    Future<void> save() => _save(t, name, cat, minutes, days, check);
    if (ok == 'save') return save();
    // 저장하지 않고 닫았다: 바꾼 것이 있으면 말없이 버리지 않고 한 번 더 저장할 기회를 준다.
    final changed = t == null || name != t.title || cat != t.category || check != t.check || days != t.days || (!check && minutes != first);
    if (!changed || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        persist: false,
        duration: const Duration(seconds: 6),
        content: Text(keepWords(tr('저장하지 않고 닫았어요.'))),
        action: SnackBarAction(label: tr('저장'), textColor: const Color(0xFFFFD24A), onPressed: save),
      ));
  }

  /// '지금까지 모두 3시간 · 5일'. 아직 한 날이 없으면 null.
  String? _totalLine(TaskItem t) {
    // 눌러서 열리는 달력과 같은 수가 나오게 같은 셈을 쓴다(지웠다 다시 만든 것·시간 재기에서 체크로 바꾼 것 포함).
    final (minutes, checked) = controller.daysOfTask(t.title);
    final m = minutes.values.fold<int>(0, (a, b) => a + b);
    final d = {...minutes.keys, ...checked}.length;
    if (d == 0) return null;
    return m == 0 ? tr('지금까지 {p0}일 체크했어요', {'p0': d}) : tr('지금까지 모두 {p0} · {p1}일', {'p0': fmtHm(m), 'p1': d});
  }

  Future<void> _save(TaskItem? t, String title, TaskCategory cat, int minutes, int days, bool check) async {
    if (t == null) {
      await controller.addTask(title, cat, minutes, days: days, check: check);
    } else {
      await controller.updateTask(
        t.id,
        title: title,
        category: cat,
        targetMinutes: check ? 0 : minutes,
        days: days,
        check: check,
      );
    }
  }
}

/// 목록을 누르고 있는 손가락과 끌고 있는 할 일을 센다.
class _Drag {
  int _fingers = 0;
  bool dragging = false;
  bool _gone = false;

  /// 놓은 할 일이 제자리로 가는 동안(0.25초)은 아직 끄는 중으로 본다.
  void dropped() => Future.delayed(const Duration(milliseconds: 300), () => dragging = false);

  /// 손을 모두 떼고 끌기도 끝나면 true, 그 전에 화면을 떠나면 false.
  Future<bool> settled() async {
    while (!_gone && (_fingers > 0 || dragging)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return !_gone;
  }
}

class _DragGuard extends StatefulWidget {
  const _DragGuard({required this.builder});
  final Widget Function(_Drag drag) builder;

  @override
  State<_DragGuard> createState() => _DragGuardState();
}

class _DragGuardState extends State<_DragGuard> {
  final _drag = _Drag();

  @override
  void dispose() {
    _drag._gone = true;
    super.dispose();
  }

  void _up(PointerEvent _) => _drag._fingers--;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _drag._fingers++,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: widget.builder(_drag),
      );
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
              FitText(_examples[cat]!, alignment: Alignment.centerLeft, style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152))),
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
    required this.resting,
    required this.dragIndex,
    required this.onPlay,
    required this.onEdit,
  });
  final TaskItem task;
  final int done;
  final bool checked;

  /// 오늘 요일에는 하지 않는 할 일.
  final bool resting;

  /// 끌어서 순서를 바꾸는 손잡이의 자리(할 일이 하나면 없다).
  final int? dragIndex;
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
              if (dragIndex case final i?)
                ReorderableDragStartListener(
                  index: i,
                  child: Semantics(
                    label: tr('끌어서 순서 바꾸기'),
                    child: const SizedBox(
                      key: Key('dragHandle'),
                      width: 36,
                      child: Center(child: Icon(Icons.drag_indicator, size: 22, color: Color(0xFFB3A58C))),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(dragIndex == null ? 12 : 0, 12, 8, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(task.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: inkColor)),
                    const SizedBox(height: 3),
                    Text(
                      resting && done == 0 && !checked
                          ? [task.category.label, daysLabel(task.days), tr('오늘은 쉬어요')].join(' · ')
                          : task.check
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
