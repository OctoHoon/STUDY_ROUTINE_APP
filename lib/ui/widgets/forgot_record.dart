import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../keep_words.dart';
import '../screens/evolve_scene.dart';
import '../screens/reward_dialog.dart';
import '../sfx.dart';
import 'currency.dart';
import 'day_clock.dart';

/// 오늘 기록 넣기(기록 버튼을 깜빡했을 때). [edit]을 주면 그 기록을 고치거나 지운다(12-20 사용자: 오늘 기록 고치기).
Future<void> showForgotRecord(BuildContext context, AppController c, {String? taskId, SessionRecord? edit}) async {
  if (c.state.active != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr('기록 중일 때는 고칠 수 없어요.'))));
    return;
  }
  final res = await showModalBottomSheet<(String, DateTime, DateTime)?>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _ForgotSheet(c: c, taskId: taskId, edit: edit),
  );
  if (res == null || !context.mounted) return;
  final species = c.state.species, before = c.stage;
  final (r, err) = edit == null ? await c.addForgotten(res.$1, res.$2, res.$3) : await c.editSession(edit, res.$1, res.$2, res.$3);
  if (!context.mounted) return;
  if (err != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(err)));
    return;
  }
  SfxPlayer.play(Sfx.goal);
  if (edit != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr('기록을 고쳤어요.'))));
    // 고쳐서 늘어난 햇살로 자랐을 때도 진화 장면을 보여 준다.
    if (species != null && c.stage > before) {
      await showEvolveScene(context, species: species, from: before, to: c.stage, name: c.state.petName ?? species.defaultPetName);
    }
  } else if (r != null && species != null) {
    await showRewardDialog(context, r, species, c);
  }
}

/// 홈 시계를 누르면 뜨는 오늘 기록 목록: 눌러서 고치기·지우기, 아래에 기록 추가.
Future<void> showTodayRecords(BuildContext context, AppController c) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final t = Theme.of(ctx).textTheme;
        final list = c.sortedSessionsOn(c.todayKey).where((s) => s.creditedMinutes > 0 || s.rawMinutes > 0).toList();
        final active = c.state.active != null;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('오늘 기록'), textAlign: TextAlign.center, style: t.titleLarge),
                const SizedBox(height: 2),
                Text(
                    list.isEmpty
                        ? tr('아직 기록이 없어요.')
                        : tr('모두 {p0} · 기록을 누르면 고치거나 지울 수 있어요.', {'p0': _hmLabel(c.creditedToday)}),
                    textAlign: TextAlign.center,
                    style: t.bodySmall),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final s in list)
                      _RecordRow(
                        key: Key('todayRec-${s.start.millisecondsSinceEpoch}'),
                        c: c,
                        s: s,
                        onTap: active ? null : () => showForgotRecord(ctx, c, edit: s),
                      ),
                  ]),
                ),
                const SizedBox(height: 10),
                if (active)
                  Text(tr('기록 중에는 고칠 수 없어요.'), textAlign: TextAlign.center, style: t.bodySmall)
                else
                  OutlinedButton.icon(
                    key: const Key('todayRecAdd'),
                    onPressed: () => showForgotRecord(ctx, c),
                    icon: const Icon(Icons.add),
                    label: Text(tr('기록 추가')),
                  ),
              ]),
            ),
          ),
        );
      },
    ),
  );
}

String _hmLabel(int m) => m < 60 ? tr('{p0}분', {'p0': m}) : (m % 60 == 0 ? tr('{p0}시간', {'p0': m ~/ 60}) : tr('{p0}시간 {p1}분', {'p0': m ~/ 60, 'p1': m % 60}));
String _clock(DateTime t) => fmtClock(t.hour, t.minute);

/// 기록 줄에서 시각을 이름 아래 줄로 내릴까. 글자가 크거나, 좁은 폰에서 '9:05 AM–10:05 AM'처럼 길면 한 줄에 다 안 들어간다.
bool clockBelowTitle(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 12 || (appLang != AppLang.ko && MediaQuery.sizeOf(context).width < 380);

class _RecordRow extends StatelessWidget {
  const _RecordRow({super.key, required this.c, required this.s, this.onTap});
  final AppController c;
  final SessionRecord s;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final task = c.recordTask(s.taskId);
    final below = clockBelowTitle(context);
    final clock = Column(crossAxisAlignment: below ? CrossAxisAlignment.start : CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
      Text('${_clock(s.start)}–${_clock(s.end)}', style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152))),
      // 중간에 쉰 시간은 기록에서 빠지니, 시간대와 분이 달라 보이는 까닭을 알려 준다.
      if (s.restMinutes > 0)
        Text(tr('휴식 {p0}', {'p0': _hmLabel(s.restMinutes)}), key: const Key('restLabel'), style: const TextStyle(fontSize: 11, color: Color(0xFF2F7A38))),
    ]);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(shape: BoxShape.circle, color: categoryColors[task?.category ?? TaskCategory.life]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.recordTitle(s.taskId), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: inkColor)),
              if (below) clock,
            ]),
          ),
          if (!below) clock,
          const SizedBox(width: 10),
          // 시간은 늘 한 줄로(폭을 고정하면 '2시간 30분'이 두 줄로 갈렸다). 모자라면 이름이 줄어든다.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64),
            child: Text(_hmLabel(s.creditedMinutes),
                maxLines: 1, softWrap: false, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: inkColor)),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, size: 20, color: Color(0xFF6F6152)),
        ]),
      ),
    );
  }
}

class _ForgotSheet extends StatefulWidget {
  const _ForgotSheet({required this.c, this.taskId, this.edit});
  final AppController c;
  final String? taskId;
  final SessionRecord? edit;

  @override
  State<_ForgotSheet> createState() => _ForgotSheetState();
}

class _ForgotSheetState extends State<_ForgotSheet> {
  /// 시간을 재는 할 일만 고를 수 있다(고치는 기록의 할 일은 바뀌었어도 보여 준다).
  List<TaskItem> get _timed => [for (final t in widget.c.state.tasks) if (!t.check || t.id == widget.edit?.taskId) t];

  late String? _task = widget.edit?.taskId ?? widget.taskId ?? _timed.firstOrNull?.id;
  late int _minutes = widget.edit == null ? 30 : (widget.edit!.creditedMinutes > 0 ? widget.edit!.creditedMinutes : widget.edit!.rawMinutes).clamp(5, Rules.dailyCapMinutes);
  late DateTime _end = widget.edit?.end ?? _freeEnd(_roundDown(widget.c.clock()));

  /// 고치는 기록에서 쉰 시간. 고쳐도 그대로 빼 둔다.
  int get _rest => widget.edit?.restMinutes ?? 0;

  /// 시간 길이를 안 바꿨으면 적힌 길이를 그대로 쓴다. 분으로 어림하면 바로 앞 기록과 몇 초 겹칠 수 있다.
  late final int _minutes0 = _minutes;
  DateTime get _start => switch (widget.edit) {
        final e? when _minutes == _minutes0 => _end.subtract(e.end.difference(e.start)),
        _ => _end.subtract(Duration(minutes: _minutes + _rest)),
      };

  @override
  void initState() {
    super.initState();
    _minutes0; // 처음 길이를 적어 둔다
  }

  /// 막대 끝: 보통 4시간, 그보다 긴 기록을 고칠 때는 그 길이까지.
  late final double _maxMinutes = (_minutes > 240 ? (_minutes / 5).ceil() * 5 : 240).toDouble();

  Future<void> _delete() async {
    final s = widget.edit!;
    final refund = widget.c.refundSeedsFor(s);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('이 기록을 지울까요?')),
        content: Text(keepWords(refund > widget.c.state.seeds
            ? tr('받은 씨앗 {p0}개도 돌려놓아요. 이미 쓴 만큼은 다음에 받을 씨앗에서 빠져요.', {'p0': refund})
            : tr('받은 씨앗 {p0}개도 돌려놓아요.', {'p0': refund}))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('그만두기'))),
          FilledButton(key: const Key('deleteSessionOk'), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('지우기'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.c.deleteSession(s);
    if (mounted) Navigator.pop(context);
  }

  /// 처음 보여 줄 끝 시각: 지금이 다른 기록과 겹치면 그 기록 시작 전으로 당긴다.
  DateTime _freeEnd(DateTime e) {
    for (var i = 0; i < 20; i++) {
      final hit = widget.c.state.sessions.where((x) => !identical(x, widget.edit) && x.start.isBefore(e) && e.subtract(Duration(minutes: _minutes)).isBefore(x.end));
      if (hit.isEmpty) return e;
      e = hit.map((x) => x.start).reduce((a, b) => a.isBefore(b) ? a : b);
    }
    return e;
  }

  static DateTime _roundDown(DateTime t) => DateTime(t.year, t.month, t.day, t.hour, t.minute - t.minute % 5);

  String _hm(DateTime t) => fmtClock(t.hour, t.minute);

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final start = _start;
    final err = c.recordTimeError(start, _end, ignore: widget.edit);
    final gone = widget.edit == null || c.taskById(widget.edit!.taskId) != null ? null : c.recordTask(widget.edit!.taskId);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      // 할 일이 많거나 글자를 키우면 창보다 길어진다. 아래 단추까지 밀어 볼 수 있게.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.edit == null ? tr('기록 추가') : tr('기록 고치기'), textAlign: TextAlign.center, style: t.titleLarge),
          const SizedBox(height: 4),
          Text(keepWords(widget.edit == null ? tr('기록 버튼을 깜빡한 오늘 기록을 넣어요. 보상도 똑같이 받아요.') : tr('할 일·시간을 바꾸면 보상도 다시 셈해요.')),
              textAlign: TextAlign.center, style: t.bodySmall),
          const SizedBox(height: 14),
          if (widget.taskId == null || widget.edit != null) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (gone == null && _timed.isEmpty) Text(keepWords(tr('시간을 재는 할 일이 없어요. 할 일 편집에서 먼저 만들어 주세요.')), style: t.bodySmall),
              for (final k in [?gone, ..._timed])
                ChoiceChip(
                  key: Key('forgotTask-${k.id}'),
                  label: Text(k.title),
                  avatar: CircleAvatar(backgroundColor: categoryColors[k.category], radius: 6),
                  selected: _task == k.id,
                  onSelected: (_) => setState(() => _task = k.id),
                ),
            ]),
            const SizedBox(height: 14),
          ] else
            Text(c.taskById(widget.taskId!)?.title ?? '', textAlign: TextAlign.center, style: t.titleMedium),
          Text(tr('얼마나 했나요?'), style: t.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final m in const [15, 30, 45, 60, 90, 120])
              ChoiceChip(
                key: Key('forgotMin-$m'),
                label: Text(m < 60 ? tr('{p0}분', {'p0': m}) : tr('{p0}시간{p1}', {'p0': m ~/ 60, 'p1': m % 60 == 0 ? '' : tr(' {p0}분', {'p0': m % 60})})),
                selected: _minutes == m,
                onSelected: (_) => setState(() => _minutes = m),
              ),
          ]),
          Slider(
            value: _minutes.toDouble(),
            min: 5,
            max: _maxMinutes,
            divisions: (_maxMinutes - 5) ~/ 5,
            label: fmtHm(_minutes),
            onChanged: (v) => setState(() => _minutes = v.round()),
          ),
          Row(children: [
            Expanded(child: Text(tr('끝난 시각'), style: t.titleSmall)),
            OutlinedButton(
              key: const Key('forgotEnd'),
              onPressed: () async {
                final p = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_end));
                if (p == null) return;
                final now = c.clock();
                var e = DateTime(now.year, now.month, now.day, p.hour, p.minute);
                // 새벽(0~4시) 하루는 전날에 붙는다: 지금이 새벽이 아닌데 고른 시각이 미래면 하루 전으로.
                if (e.isAfter(now)) e = addDays(e, -1);
                setState(() => _end = e);
              },
              child: Text(_hm(_end)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('${_hm(start)} – ${_hm(_end)} · ${fmtHm(_minutes)}${_rest > 0 ? tr(' (휴식 {p0})', {'p0': fmtHm(_rest)}) : ''}', textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: inkColor)),
          if (err != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(keepWords(err),
                  key: const Key('forgotError'),
                  textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: const Color(0xFFD64545))),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('forgotSave'),
            onPressed: _task == null || err != null ? null : () => Navigator.pop(context, (_task!, start, _end)),
            child: Padding(padding: const EdgeInsets.all(10), child: Text(widget.edit == null ? tr('넣기') : tr('고치기'))),
          ),
          if (widget.edit != null)
            TextButton.icon(
              key: const Key('recDelete'),
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline, color: Color(0xFFD64545)),
              label: Text(tr('이 기록 지우기'), style: TextStyle(color: Color(0xFFD64545))),
            ),
        ]),
      ),
    );
  }
}
