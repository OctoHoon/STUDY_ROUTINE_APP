import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../l10n/tr.dart';
import 'currency.dart';
import 'day_clock.dart';

/// 할 일 하나만 보는 달력: 어느 날 얼마나 했는지. 기록 탭의 할 일별 줄과 할 일 고치기 창에서 연다.
Future<void> showTaskCalendar(BuildContext context, AppController c, String title, TaskCategory category, {DateTime? month}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFFFFBF2),
      builder: (_) => _TaskCalendar(c: c, title: title, category: category, month: month),
    );

class _TaskCalendar extends StatefulWidget {
  const _TaskCalendar({required this.c, required this.title, required this.category, this.month});
  final AppController c;
  final String title;
  final TaskCategory category;
  final DateTime? month;

  @override
  State<_TaskCalendar> createState() => _TaskCalendarState();
}

class _TaskCalendarState extends State<_TaskCalendar> {
  late final Map<String, int> _minutes;
  late final Set<String> _checked;
  late final DateTime _now = DateTime.parse(widget.c.todayKey);
  late DateTime _month = DateTime((widget.month ?? _now).year, (widget.month ?? _now).month);

  @override
  void initState() {
    super.initState();
    final (minutes, checked) = widget.c.daysOfTask(widget.title);
    _minutes = minutes;
    _checked = checked;
  }

  static String _short(int m) => m < 60 ? '$m' : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final col = categoryColors[widget.category]!;
    final prefix = dayKey(_month).substring(0, 7);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = _month.weekday % 7;
    final doneDays = {..._minutes.keys, ..._checked};
    final inMonth = doneDays.where((d) => d.startsWith('$prefix-')).length;
    final monthMinutes = _minutes.entries.where((e) => e.key.startsWith('$prefix-')).fold<int>(0, (a, e) => a + e.value);
    final all = _minutes.values.fold<int>(0, (a, b) => a + b);
    String line(int m, int d) => [if (m > 0) fmtHm(m), tr('{p0}일', {'p0': d})].join(' · ');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, textAlign: TextAlign.center, style: t.titleLarge),
          const SizedBox(height: 2),
          Text(tr('지금까지 {p0}', {'p0': line(all, doneDays.length)}),
              key: const Key('taskCalTotal'), textAlign: TextAlign.center, style: t.bodySmall),
          const SizedBox(height: 8),
          Row(children: [
            IconButton(
              key: const Key('taskCalPrev'),
              tooltip: tr('지난달'),
              onPressed: prefix.compareTo(widget.c.firstUseDay.substring(0, 7)) > 0
                  ? () => setState(() => _month = DateTime(_month.year, _month.month - 1))
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(children: [
                Text(DateFormat.yMMMM(appLang.name).format(_month), textAlign: TextAlign.center, style: t.titleMedium),
                Text(line(monthMinutes, inMonth),
                    key: const Key('taskCalMonth'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF2F7A38), fontWeight: FontWeight.w700)),
              ]),
            ),
            IconButton(
              tooltip: tr('다음 달'),
              onPressed: _month.isBefore(DateTime(_now.year, _now.month))
                  ? () => setState(() => _month = DateTime(_month.year, _month.month + 1))
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < lead; i++) const SizedBox(),
              for (var d = 1; d <= days; d++) _cell(DateTime(_month.year, _month.month, d), col),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _cell(DateTime d, Color col) {
    final k = dayKey(d);
    final m = _minutes[k] ?? 0;
    final on = m > 0 || _checked.contains(k);
    final today = k == widget.c.todayKey;
    return Semantics(
      label: [DateFormat.MMMMd(appLang.name).format(d), if (m > 0) fmtHm(m) else if (on) tr('체크')].join(', '),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: on ? Color.lerp(col, Colors.white, 0.45) : const Color(0xFFF6EEDD),
          borderRadius: BorderRadius.circular(9),
          border: today ? Border.all(color: inkColor, width: 2) : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${d.day}', style: TextStyle(fontSize: 11, color: k.compareTo(widget.c.todayKey) > 0 ? Colors.black26 : Colors.black54)),
              // 한 날은 분, 체크만 한 날은 체크 표시.
              if (m > 0)
                Text(_short(m), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: inkColor))
              else if (on)
                const Icon(Icons.check_rounded, size: 17, color: inkColor)
              else
                const SizedBox(height: 17),
            ]),
          ),
        ),
      ),
    );
  }
}
