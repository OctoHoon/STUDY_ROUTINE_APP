import 'dart:math' as math;

import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/forgot_record.dart';
import '../keep_words.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/currency.dart';
import 'day_close_sheet.dart' show keepNoteDraft;
import '../widgets/day_clock.dart';
import '../widgets/task_calendar.dart';
import '../widgets/pet_sprite.dart';
import '../widgets/pet_stamp.dart';

const _stampInk = stampInk;

/// 기록: 달마다 출석 도장 달력, 날짜를 누르면 그날의 하루 시계·활동·한 줄 일기.
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  int _monthOffset = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    // 새벽 4시 전은 아직 어제라, 달도 그 하루를 따른다.
    final now = DateTime.parse(c.todayKey);
    final month = DateTime(now.year, now.month + _monthOffset, 1);
    final firstMonth = c.firstUseDay.substring(0, 7);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final lead = month.weekday % 7; // 일요일 시작
    final prefix = dayKey(month).substring(0, 7);
    final stampCount = c.state.stamps.where((k) => k.startsWith('$prefix-')).length;
    final monthMinutes = c.state.sessions
        .where((s) => s.day.startsWith('$prefix-'))
        .fold<int>(0, (a, s) => a + s.creditedMinutes);
    final goalDays = c.state.stamps.where((k) => k.startsWith('$prefix-') && c.goalMetOn(k)).length;
    final rows = _monthRows(c, prefix);
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
      children: [
        Row(children: [
          IconButton(
            key: const Key('prevMonth'),
            tooltip: tr('지난달'),
            // 앱을 쓰기 전 달로는 가지 않는다.
            onPressed: dayKey(month).substring(0, 7).compareTo(firstMonth) > 0 ? () => setState(() => _monthOffset--) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: InkWell(
              key: const Key('monthTitle'),
              borderRadius: BorderRadius.circular(10),
              onTap: _monthOffset == 0 ? null : () => setState(() => _monthOffset = 0),
              child: Column(children: [
                Text(DateFormat.yMMMM(appLang.name).format(month), textAlign: TextAlign.center, style: t.headlineSmall),
                if (_monthOffset != 0)
                  Text(tr('이번 달로'), style: const TextStyle(fontSize: 12, color: Color(0xFF2F7A38), fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          IconButton(
            key: const Key('nextMonth'),
            tooltip: tr('다음 달'),
            // 다음 달까지는 미리 휴가를 정할 수 있게 넘어간다.
            onPressed: _monthOffset < 1 ? () => setState(() => _monthOffset++) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
        // ✦가 무슨 뜻인지 여기서 함께 알려 준다.
        Text([
          tr('도장 {p0}개', {'p0': stampCount}),
          if (goalDays > 0) tr('✦ 목표 달성 {p0}일', {'p0': goalDays}),
          if (monthMinutes > 0) fmtHm(monthMinutes),
          if (c.vacationsUsedInMonth(month) > 0) tr('휴가 {p0}일', {'p0': c.vacationsUsedInMonth(month)}),
        ].join(' · '), key: const Key('monthSummary'), textAlign: TextAlign.center, style: t.bodyMedium),
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, w) in [tr('일'), tr('월'), tr('화'), tr('수'), tr('목'), tr('금'), tr('토')].indexed)
            Expanded(
              child: Center(
                child: Text(w,
                    style: t.bodySmall?.copyWith(
                        color: i == 0 ? _stampInk : i == 6 ? const Color(0xFF5B9EE8) : null)),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          childAspectRatio: 0.86,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= days; d++) _dayCell(context, c, DateTime(month.year, month.month, d)),
          ],
        ),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 16),
          _MonthTasks(controller: c, month: month, rows: rows, current: _monthOffset == 0),
        ],
        // 최근 7일은 이번 달을 볼 때만(지난달 아래에 이번 주가 나오면 헷갈린다).
        if (_monthOffset == 0) ...[
          const SizedBox(height: 16),
          WeekSummaryCard(controller: c),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _dayCell(BuildContext context, AppController c, DateTime d) {
    final k = dayKey(d);
    final stamped = c.state.stamps.contains(k);
    final vacation = c.state.vacations.contains(k);
    final hasNote = c.noteOn(k).isNotEmpty;
    final isToday = k == c.todayKey;
    final future = d.isAfter(DateTime.parse(c.todayKey));
    final species = c.state.species;
    return GestureDetector(
      key: Key('day-$k'),
      onTap: () => showDaySheet(context, c, d),
      child: Semantics(
        label: [
          DateFormat.MMMMd(appLang.name).format(d),
          if (stamped) tr('도장'),
          if (vacation) tr('휴가'),
          if (!future && c.creditedOn(k) > 0) fmtHm(c.creditedOn(k)),
        ].join(', '),
        excludeSemantics: true,
        child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: vacation ? const Color(0xFFE3EEFF) : const Color(0xFFFFFBF2),
          border: Border.all(
            color: isToday ? inkColor : const Color(0xFFEADFCB),
            width: isToday ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(children: [
          Positioned(
            left: 4,
            top: 2,
            child: Text('${d.day}',
                style: TextStyle(
                    fontSize: 12,
                    color: future ? Colors.black26 : Colors.black54,
                    fontWeight: isToday ? FontWeight.bold : null)),
          ),
          if (stamped && species != null && c.goalMetOn(k))
            const Positioned(
              right: 2,
              top: 1,
              child: Text('✦', key: Key('goalSparkle'), style: TextStyle(fontSize: 10, color: Color(0xFFFFB300))),
            ),
          if (stamped && species != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: PetStamp(
                  // 그날 함께한 펫으로 찍는다(펫을 바꿔도 지난 도장은 그대로).
                  asset: switch (c.petsBetween(k, k)) {
                    [final p, ...] when p.species != species => petStageAsset(p.species, p.stage.clamp(0, p.species.lastStage)),
                    _ => petStageAsset(species, c.stage),
                  },
                  // 날짜마다 조금씩 다르게 기울여 손으로 찍은 느낌.
                  turn: ((d.day * 37) % 21 - 10) / 100,
                ),
              ),
            )
          else if (!future && c.creditedOn(k) > 0)
            // 기록은 했지만 아직 도장 전(오늘 마감 전 등): 한 시간을 작게.
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_short(c.creditedOn(k)),
                    key: Key('dayMinutes-$k'),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF6F6152), fontWeight: FontWeight.bold)),
              ),
            )
          else if (vacation)
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(tr('휴가'), style: TextStyle(fontSize: 12, color: Color(0xFF5B7FB8))),
              ),
            ),
          if (hasNote)
            const Positioned(right: 2, bottom: 1, child: Icon(Icons.edit_note, size: 13, color: Colors.black45)),
        ]),
      ),
      ),
    );
  }
}

String _eulReul(String w) {
  final u = w.codeUnitAt(w.length - 1);
  if (u < 0xAC00 || u > 0xD7A3) return tr('을(를)');
  return (u - 0xAC00) % 28 == 0 ? tr('를') : tr('을');
}

/// 그 달 할 일 한 줄: 이름·분류·분·한 날 수. 체크만 하는 할 일은 분이 0.
typedef _TaskRow = ({String title, TaskCategory cat, int minutes, int days});

/// 그 달에 한 할 일들(시간 많은 순, 체크만 하는 것은 뒤에 날 수 순).
/// 이름이 같으면 한 줄로 모으고, 이름을 알 수 없는 옛 기록은 뺀다(달 합계에는 들어 있다).
List<_TaskRow> _monthRows(AppController c, String prefix) {
  final min = <String, int>{};
  final days = <String, Set<String>>{};
  final cats = <String, TaskCategory>{};
  void add(TaskItem? t, String day, int m) {
    if (t == null) return;
    min[t.title] = (min[t.title] ?? 0) + m;
    (days[t.title] ??= {}).add(day);
    cats[t.title] = t.category;
  }

  for (final s in c.state.sessions) {
    if (s.creditedMinutes > 0 && s.day.startsWith('$prefix-')) add(c.recordTask(s.taskId), s.day, s.creditedMinutes);
  }
  for (final e in c.state.checks.entries) {
    if (!e.key.startsWith('$prefix-')) continue;
    for (final id in e.value.keys) {
      add(c.recordTask(id), e.key, 0);
    }
  }
  return [for (final k in min.keys) (title: k, cat: cats[k]!, minutes: min[k]!, days: days[k]!.length)]
    ..sort((a, b) => a.minutes != b.minutes ? b.minutes.compareTo(a.minutes) : b.days.compareTo(a.days));
}

/// 그 달 할 일별 시간. 누르면 그 할 일만의 달력이 열린다.
class _MonthTasks extends StatelessWidget {
  const _MonthTasks({required this.controller, required this.month, required this.rows, required this.current});
  final AppController controller;
  final DateTime month;
  final List<_TaskRow> rows;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final top = rows.first.minutes;
    const sub = Color(0xFF6F6152);
    return Container(
      key: const Key('monthTasks'),
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: inkColor, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
              current ? tr('이번 달 할 일별') : tr('{p0} 할 일별', {'p0': DateFormat.MMMM(appLang.name).format(month)}),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: inkColor)),
        ),
        const SizedBox(height: 4),
        for (final r in rows)
          InkWell(
            key: Key('monthTask-${r.title}'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => showTaskCalendar(context, controller, r.title, r.cat, month: month),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      if (r.minutes == 0) ...[
                        Icon(Icons.check_box_rounded, size: 16, color: categoryColors[r.cat]),
                        const SizedBox(width: 4),
                      ],
                      Expanded(child: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: inkColor))),
                      const SizedBox(width: 8),
                      Text([tr('{p0}일', {'p0': r.days}), if (r.minutes > 0) fmtHm(r.minutes)].join(' · '),
                          style: const TextStyle(fontSize: 13, color: sub)),
                    ]),
                    if (r.minutes > 0) ...[
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: r.minutes / top,
                          minHeight: 8,
                          backgroundColor: const Color(0xFFF1E9D8),
                          color: categoryColors[r.cat],
                        ),
                      ),
                    ],
                  ]),
                ),
                const Icon(Icons.chevron_right, size: 20, color: sub),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// 이번 주(오늘까지 7일) 요약: 총 시간·지난주 대비, 많이 한 활동, 목표 달성일, 연속 출석, 날마다 막대.
class WeekSummaryCard extends StatelessWidget {
  const WeekSummaryCard({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final today = DateTime.parse(c.todayKey);
    final days = [for (var i = 6; i >= 0; i--) addDays(today, -i)];
    final perDay = <String, Map<TaskCategory, int>>{};
    final byCat = <TaskCategory, int>{};
    for (final d in days) {
      final m = <TaskCategory, int>{};
      for (final (cat, min) in c.segmentsOn(dayKey(d))) {
        m[cat] = (m[cat] ?? 0) + min;
        byCat[cat] = (byCat[cat] ?? 0) + min;
      }
      perDay[dayKey(d)] = m;
    }
    final total = byCat.values.fold(0, (a, b) => a + b);
    var lastWeek = 0;
    for (var i = 7; i < 14; i++) {
      lastWeek += c.creditedOn(dayKey(addDays(today, -i)));
    }
    final goal = c.todayGoalMinutes;
    final goalDays = days.where((d) => c.goalMetOn(dayKey(d))).length;
    TaskCategory? top;
    for (final e in byCat.entries) {
      if (top == null || e.value > byCat[top]!) top = e.key;
    }
    final maxDay = perDay.values
        .map((m) => m.values.fold(0, (a, b) => a + b))
        .fold<int>(goal > 0 ? goal : 60, (a, b) => b > a ? b : a);
    final diff = total - lastWeek;
    // 앱을 쓴 지 7일이 안 됐으면 '그 전 7일'이 없다(12-24 점검: 첫날부터 '그 전보다 +40분').
    final weekAgo = addDays(today, -6);
    final hasPrev = c.state.sessions.any((x) => x.start.isBefore(DateTime(weekAgo.year, weekAgo.month, weekAgo.day)));
    final name = c.state.petName ?? '';
    final line = total == 0
        ? tr('이번 주는 아직 조용하네. 오늘 5분만 같이 해 볼까?')
        : top != null
            ? tr('요즘 일주일은 {p0}{p1} 제일 많이 했네! {p2}', {'p0': top.label, 'p1': _eulReul(top.label), 'p2': !hasPrev || diff == 0 ? tr('이대로 쭉 가 보자!') : diff > 0 ? tr('그 전 일주일보다 더 해냈어.') : tr('천천히 가도 괜찮아.')})
            : '';
    const sub = Color(0xFF6F6152);
    return Container(
      key: const Key('weekSummary'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        border: Border.all(color: inkColor, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(tr('최근 7일'), style: TextStyle(fontSize: 16, color: inkColor, fontWeight: FontWeight.bold)),
          Text('${DateFormat('M/d').format(days.first)}${appLang == AppLang.ko ? ' ~ ' : ' – '}${DateFormat('M/d').format(days.last)}',
              style: const TextStyle(fontSize: 12, color: sub)),
        ]),
        const SizedBox(height: 6),
        // 길면 비교 글을 다음 줄로 내린다.
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.end, children: [
          Text(fmtHm(total), key: const Key('weekTotal'), style: const TextStyle(fontSize: 26, color: inkColor, fontWeight: FontWeight.bold)),
          if (hasPrev && (lastWeek > 0 || total > 0))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                diff == 0 ? tr('그 전 7일과 같아요') : tr('그 전 7일보다 {p0}{p1}', {'p0': diff > 0 ? '+' : '-', 'p1': fmtHm(diff.abs())}),
                style: TextStyle(fontSize: 13, color: diff >= 0 ? const Color(0xFF2F7A38) : sub),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _stat(tr('많이 한 활동'), top == null ? '-' : top.label, top == null ? null : categoryColors[top]),
          _stat(tr('목표 달성'), tr('{p0}일', {'p0': goalDays}), null),
          _stat(tr('연속 출석'), tr('{p0}일', {'p0': c.streak}), null),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: math.max(100, 78 + MediaQuery.textScalerOf(context).scale(12) * 1.5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in days)
              Expanded(child: _bar(c, d, perDay[dayKey(d)]!, maxDay, goal)),
          ]),
        ),
        if (line.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            if (c.state.species != null) PixelImage(petStageAsset(c.state.species!, c.stage), size: 32),
            const SizedBox(width: 6),
            Expanded(child: Text(keepWords(name.isEmpty ? line : '$name: $line'), style: const TextStyle(fontSize: 13, color: inkColor))),
          ]),
        ],
      ]),
    );
  }

  Widget _stat(String label, String value, Color? dot) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(color: const Color(0xFFF6EEDD), borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152)))),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (dot != null)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(color: dot, border: Border.all(color: inkColor, width: 1.5), borderRadius: BorderRadius.circular(3)),
                ),
              Text(value, style: const TextStyle(fontSize: 15, color: inkColor, fontWeight: FontWeight.bold)),
            ])),
          ]),
        ),
      );

  Widget _bar(AppController c, DateTime d, Map<TaskCategory, int> m, int maxDay, int goal) {
    final k = dayKey(d);
    final isToday = k == c.todayKey;
    final stamped = c.state.stamps.contains(k);
    const h = 60.0;
    return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
      SizedBox(
        height: h,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          if (goal > 0)
            Positioned(
              bottom: h * (goal / maxDay).clamp(0.0, 1.0),
              left: 4,
              right: 4,
              child: Container(height: 1, color: const Color(0x55FFB300)),
            ),
          Container(
            width: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: const Color(0xFFF1E9DA),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              for (final cat in TaskCategory.values.reversed)
                if ((m[cat] ?? 0) > 0)
                  Container(height: h * (m[cat]! / maxDay).clamp(0.0, 1.0), color: categoryColors[cat]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 4),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(DateFormat('E', appLang.name).format(d),
            maxLines: 1,
            style: TextStyle(fontSize: 12, color: isToday ? inkColor : const Color(0xFF6F6152), fontWeight: isToday ? FontWeight.bold : null)),
      ),
      SizedBox(
        height: 12,
        child: stamped ? const Icon(Icons.circle, size: 7, color: _stampInk) : null,
      ),
    ]);
  }
}

/// 그날의 하루 시계, 활동 목록, 한 줄 일기를 보여 주는 시트.
Future<void> showDaySheet(BuildContext context, AppController c, DateTime d) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFFFFFBF2),
    builder: (_) => _DaySheet(controller: c, day: d),
  );
}

class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.controller, required this.day});
  final AppController controller;
  final DateTime day;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late final TextEditingController _note;
  late DateTime _day = widget.day;
  String get _key => dayKey(_day);

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: widget.controller.noteOn(_key));
  }

  void _keepNote() {
    if (_key.compareTo(widget.controller.todayKey) <= 0) keepNoteDraft(widget.controller, _key, _note.text);
  }

  /// 창을 닫지 않고 앞뒤 날로 넘긴다. 쓰던 일기는 그날 것으로 남긴다.
  void _go(int n) {
    _keepNote();
    FocusScope.of(context).unfocus();
    setState(() {
      _day = addDays(_day, n);
      _note.text = widget.controller.noteOn(_key);
    });
  }

  @override
  void dispose() {
    _keepNote();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sessions = c.sortedSessionsOn(_key).where((s) => s.creditedMinutes > 0).toList();
    final checks = c.checksOn(_key);
    final total = sessions.fold<int>(0, (a, s) => a + s.creditedMinutes);
    final stamped = c.state.stamps.contains(_key);
    final vacation = c.state.vacations.contains(_key);
    final future = _key.compareTo(c.todayKey) > 0;
    final isToday = _key == c.todayKey;
    final species = c.state.species;
    final t = Theme.of(context).textTheme;
    // 글자를 많이 키우면 시각을 이름 아래 줄로 내린다(한 줄에 다 안 들어가서).
    final bigText = MediaQuery.textScalerOf(context).scale(10) > 13;
    Widget clock(SessionRecord s) =>
        Text('${fmtClock(s.start.hour, s.start.minute)}–${fmtClock(s.end.hour, s.end.minute)}', style: t.bodySmall);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconButton(
              key: const Key('prevDay'),
              tooltip: tr('전날'),
              onPressed: _key.compareTo(c.firstUseDay) > 0 ? () => _go(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(DateFormat(tr('M월 d일 EEEE'), appLang.name).format(_day), style: t.titleLarge),
              ),
            ),
            IconButton(
              key: const Key('nextDay'),
              tooltip: tr('다음 날'),
              onPressed: _key.compareTo(c.todayKey) < 0 ? () => _go(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
          Text(
            stamped
                ? sessions.isEmpty ? tr('출석 도장 쾅!') : tr('출석 도장 쾅! · 씨앗 {p0}개', {'p0': sessions.fold<int>(0, (a, s) => a + s.seeds)})
                : vacation
                    ? (future || isToday ? tr('쉬어 가는 휴가예요') : tr('쉬어 가는 휴가였어요'))
                    : future
                        ? tr('아직 오지 않은 날이에요')
                        : isToday
                            ? (total > 0 || checks.isNotEmpty ? tr('아직 도장 전이에요') : tr('오늘은 아직 기록이 없어요'))
                            : c.state.restDays.contains(_key)
                                ? tr('할 일이 없는 요일이라 쉬었어요')
                                : checks.isNotEmpty ? tr('체크만 하고 지나간 날이에요') : tr('기록이 없는 날이에요'),
            textAlign: TextAlign.center,
            style: t.bodyMedium,
          ),
          if (stamped && c.goalMetOn(_key))
            Text(tr('✦ 목표 달성'),
                key: const Key('dayGoalMet'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFFC98A00), fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (species != null && !future)
            Center(
              child: DayClock(
                parts: clockPartsOn(c, _key),
                nowHour: _key == c.todayKey ? hourNowOf(c.clock()) : null,
                species: species,
                stage: c.stage,
                label: fmtHm(total),
                sublabel: tr('하루 기록'),
                size: 200,
              ),
            ),
          const SizedBox(height: 8),
          for (final s in sessions)
            InkWell(
              // 오늘 기록은 눌러서 지울 수 있다(잘못 켠 기록 정리).
              onTap: _key == c.todayKey && c.state.active == null ? () async {
                await showForgotRecord(context, c, edit: s);
                if (mounted) setState(() {});
              } : null,
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: categoryColors[c.recordTask(s.taskId)?.category ?? TaskCategory.life],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.recordTitle(s.taskId), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyLarge),
                    if (bigText) clock(s),
                  ]),
                ),
                if (!bigText) clock(s),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 52),
                  child: Text(fmtHm(s.creditedMinutes), maxLines: 1, softWrap: false, textAlign: TextAlign.right, style: t.bodyLarge),
                ),
              ]),
            ),
            ),
          // 체크만 한 할 일은 시각과 함께 보여 준다.
          for (final (task, at) in checks)
            Padding(
              key: Key('dayCheck-${task?.id}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.check_box_rounded, size: 16, color: categoryColors[task?.category ?? TaskCategory.life]),
                const SizedBox(width: 6),
                Expanded(child: Text(task?.title ?? tr('one::기록'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyLarge)),
                Text(fmtClock(at ~/ 60, at % 60), style: t.bodySmall),
              ]),
            ),
          if (_key == c.todayKey && c.state.active == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('dayForgot'),
                onPressed: () async {
                  await showForgotRecord(context, c);
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(sessions.isEmpty ? tr('기록 추가') : tr('기록 추가 · 기록을 누르면 고칠 수 있어요')),
              ),
            ),
          if (c.fortuneOn(_key) case final f?) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('dayFortune'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6D8),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('🍑 ${niceLines(f)}', style: t.bodyMedium),
            ),
          ],
          const SizedBox(height: 12),
          if (!future) ...[
          Text(tr('한 줄 일기'), style: t.titleSmall),
          const SizedBox(height: 6),
          TextField(
            key: const Key('noteField'),
            controller: _note,
            maxLength: 100,
            decoration: InputDecoration(
              hintText: tr('오늘은 어땠나요?'),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          ],
          Row(children: [
            // 기록·도장이 있는 날은 휴가로 바꿀 일이 없다.
            // 앱을 쓰기 전 날도 휴가로 칠 일이 없다(12-24 점검).
            if (vacation || (!stamped && sessions.isEmpty && checks.isEmpty && _key.compareTo(c.firstUseDay) >= 0))
            TextButton(
              onPressed: () async {
                await c.toggleVacation(_day);
                if (mounted) setState(() {});
              },
              child: Text(vacation ? tr('휴가 취소') : tr('휴가로 지정')),
            ),
            const Spacer(),
            FilledButton(
              key: const Key('saveNote'),
              onPressed: () async {
                if (!future) await c.setNote(_key, _note.text);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: Text(future ? tr('닫기') : tr('저장')),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// 달력 칸용 짧은 시간(40분, 3:10).
String _short(int m) => m < 60 ? tr('{p0}분', {'p0': m}) : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
