import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../keep_words.dart';
import '../screens/reward_dialog.dart';
import '../sfx.dart';
import 'currency.dart';
import 'day_clock.dart';

/// 기록 버튼을 깜빡하고 안 눌렀을 때 오늘 기록을 넣는 창(12-20 사용자 입장 점검).
Future<void> showForgotRecord(BuildContext context, AppController c, {String? taskId, bool yesterday = false}) async {
  if (c.state.active != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('기록 중일 때는 넣을 수 없어요.')));
    return;
  }
  final res = await showModalBottomSheet<(String, DateTime, DateTime)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _ForgotSheet(c: c, taskId: taskId, yesterday: yesterday),
  );
  if (res == null || !context.mounted) return;
  final species = c.state.species;
  final (r, err) = await c.addForgotten(res.$1, res.$2, res.$3);
  if (!context.mounted) return;
  if (err != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(err)));
    return;
  }
  SfxPlayer.play(Sfx.goal);
  if (r != null && species != null) await showRewardDialog(context, r, species, c);
}

class _ForgotSheet extends StatefulWidget {
  const _ForgotSheet({required this.c, this.taskId, this.yesterday = false});
  final AppController c;
  final String? taskId;
  final bool yesterday;

  @override
  State<_ForgotSheet> createState() => _ForgotSheetState();
}

class _ForgotSheetState extends State<_ForgotSheet> {
  late String? _task = widget.taskId ?? (widget.c.state.tasks.isEmpty ? null : widget.c.state.tasks.first.id);
  int _minutes = 30;
  late bool _yesterday = widget.yesterday;
  late DateTime _end = _freeEnd(_yesterday ? _at(widget.c.yesterdayKey, 21, 0) : _roundDown(widget.c.clock()));

  /// 논리 하루 [day]의 h:m. 새벽 0~4시는 다음 달력 날짜에 붙는다.
  static DateTime _at(String day, int h, int m) {
    final b = DateTime.parse(day);
    return DateTime(b.year, b.month, b.day + (h < dayStartHour ? 1 : 0), h, m);
  }

  void _setDay(bool y) {
    if (y == _yesterday) return;
    final c = widget.c;
    setState(() {
      _yesterday = y;
      _end = _freeEnd(y ? _at(c.yesterdayKey, 21, 0) : _roundDown(c.clock()));
    });
  }

  bool _overlaps(DateTime start, DateTime end) =>
      widget.c.state.sessions.any((x) => x.start.isBefore(end) && start.isBefore(x.end));

  /// 처음 보여 줄 끝 시각: 지금이 다른 기록과 겹치면 그 기록 시작 전으로 당긴다.
  DateTime _freeEnd(DateTime e) {
    for (var i = 0; i < 20; i++) {
      final hit = widget.c.state.sessions.where((x) => x.start.isBefore(e) && e.subtract(Duration(minutes: _minutes)).isBefore(x.end));
      if (hit.isEmpty) return e;
      e = hit.map((x) => x.start).reduce((a, b) => a.isBefore(b) ? a : b);
    }
    return e;
  }

  static DateTime _roundDown(DateTime t) => DateTime(t.year, t.month, t.day, t.hour, t.minute - t.minute % 5);

  String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final start = _end.subtract(Duration(minutes: _minutes));
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('깜빡한 기록 넣기', textAlign: TextAlign.center, style: t.titleLarge),
          const SizedBox(height: 4),
          Text(keepWords('기록 버튼을 깜빡한 시간을 오늘이나 어제에 넣어요. 보상도 똑같이 받아요.'), textAlign: TextAlign.center, style: t.bodySmall),
          const SizedBox(height: 12),
          Center(
            child: SegmentedButton<bool>(
              key: const Key('forgotDay'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('오늘')),
                ButtonSegment(value: true, label: Text('어제')),
              ],
              selected: {_yesterday},
              onSelectionChanged: (v) => _setDay(v.first),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.taskId == null) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in c.state.tasks)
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
          Text('얼마나 했나요?', style: t.titleSmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final m in const [15, 30, 45, 60, 90, 120])
              ChoiceChip(
                key: Key('forgotMin-$m'),
                label: Text(m < 60 ? '$m분' : '${m ~/ 60}시간${m % 60 == 0 ? '' : ' ${m % 60}분'}'),
                selected: _minutes == m,
                onSelected: (_) => setState(() => _minutes = m),
              ),
          ]),
          Slider(
            value: _minutes.toDouble(),
            min: 5,
            max: 240,
            divisions: 47,
            label: '$_minutes분',
            onChanged: (v) => setState(() => _minutes = v.round()),
          ),
          Row(children: [
            Text('끝난 시각', style: t.titleSmall),
            const Spacer(),
            OutlinedButton(
              key: const Key('forgotEnd'),
              onPressed: () async {
                final p = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_end));
                if (p == null) return;
                setState(() => _end = _at(_yesterday ? c.yesterdayKey : c.todayKey, p.hour, p.minute));
              },
              child: Text(_hm(_end)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('${_yesterday ? '어제 ' : ''}${_hm(start)} – ${_hm(_end)} · $_minutes분', textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: inkColor)),
          if (_overlaps(start, _end))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('그 시간엔 이미 다른 기록이 있어요. 끝난 시각을 바꿔 주세요.',
                  textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: const Color(0xFFD64545))),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('forgotSave'),
            onPressed: _task == null || _overlaps(start, _end) ? null : () => Navigator.pop(context, (_task!, start, _end)),
            child: const Padding(padding: EdgeInsets.all(10), child: Text('넣기')),
          ),
        ]),
      ),
    );
  }
}
