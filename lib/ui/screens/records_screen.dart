import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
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
    final now = c.clock();
    final month = DateTime(now.year, now.month + _monthOffset, 1);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final lead = month.weekday % 7; // 일요일 시작
    final prefix = dayKey(month).substring(0, 7);
    final stampCount = c.state.stamps.where((k) => k.startsWith('$prefix-')).length;
    final monthMinutes = c.state.sessions
        .where((s) => logicalDayKey(s.end).startsWith('$prefix-'))
        .fold<int>(0, (a, s) => a + s.creditedMinutes);
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
      children: [
        Row(children: [
          IconButton(
            key: const Key('prevMonth'),
            onPressed: () => setState(() => _monthOffset--),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(DateFormat.yMMMM('ko').format(month),
                textAlign: TextAlign.center, style: t.headlineSmall),
          ),
          IconButton(
            key: const Key('nextMonth'),
            onPressed: _monthOffset < 0 ? () => setState(() => _monthOffset++) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
        Text('도장 $stampCount개 · ${_hm(monthMinutes)}${c.vacationsUsedInMonth(month) > 0 ? ' · 휴가 ${c.vacationsUsedInMonth(month)}일' : ''}',
            textAlign: TextAlign.center, style: t.bodyMedium),
        const SizedBox(height: 2),
        Text('날짜를 누르면 그날 기록과 한 줄 일기를 볼 수 있어요',
            textAlign: TextAlign.center, style: t.bodySmall),
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, w) in ['일', '월', '화', '수', '목', '금', '토'].indexed)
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
        const SizedBox(height: 20),
        WeekSummaryCard(controller: c),
        const SizedBox(height: 12),
        _FortuneBox(controller: c),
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
      onTap: future ? null : () => showDaySheet(context, c, d),
      onLongPress: () => _toggleVacation(context, c, d),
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
          if (stamped && species != null && c.creditedOn(k) >= c.todayGoalMinutes)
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
                    style: const TextStyle(fontSize: 11, color: Color(0xFF8A7A6A), fontWeight: FontWeight.bold)),
              ),
            )
          else if (vacation)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('휴가', style: TextStyle(fontSize: 12, color: Color(0xFF5B7FB8))),
              ),
            ),
          if (hasNote)
            const Positioned(right: 3, top: 3, child: Icon(Icons.edit_note, size: 13, color: Colors.black45)),
        ]),
      ),
    );
  }

  Future<void> _toggleVacation(BuildContext context, AppController c, DateTime d) async {
    final ok = await c.toggleVacation(d);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이번 달 휴가를 다 썼어요.')),
      );
    }
  }
}

String _eulReul(String w) {
  final u = w.codeUnitAt(w.length - 1);
  if (u < 0xAC00 || u > 0xD7A3) return '을(를)';
  return (u - 0xAC00) % 28 == 0 ? '를' : '을';
}

String _hm(int minutes) {
  if (minutes < 60) return '$minutes분';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h시간' : '$h시간 $m분';
}

/// 이번 주(오늘까지 7일) 요약: 총 시간·지난주 대비, 많이 한 활동, 목표 달성일, 연속 출석, 날마다 막대.
class WeekSummaryCard extends StatelessWidget {
  const WeekSummaryCard({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final today = DateTime.parse(c.todayKey);
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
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
      lastWeek += c.creditedOn(dayKey(today.subtract(Duration(days: i))));
    }
    final goal = c.todayGoalMinutes;
    final goalDays = days.where((d) => goal > 0 && c.creditedOn(dayKey(d)) >= goal).length;
    TaskCategory? top;
    for (final e in byCat.entries) {
      if (top == null || e.value > byCat[top]!) top = e.key;
    }
    final maxDay = perDay.values
        .map((m) => m.values.fold(0, (a, b) => a + b))
        .fold<int>(goal > 0 ? goal : 60, (a, b) => b > a ? b : a);
    final diff = total - lastWeek;
    final name = c.state.petName ?? '';
    final line = total == 0
        ? '이번 주는 아직 조용하네. 오늘 5분만 같이 해 볼까?'
        : top != null
            ? '이번 주엔 ${top.label}${_eulReul(top.label)} 제일 많이 했네! ${diff >= 0 ? '지난주보다 더 해냈어.' : '천천히 가도 괜찮아.'}'
            : '';
    const sub = Color(0xFF8A7A6A);
    return Container(
      key: const Key('weekSummary'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        border: Border.all(color: inkColor, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('이번 주', style: TextStyle(fontSize: 16, color: inkColor, fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          Text('${DateFormat('M/d').format(days.first)} ~ ${DateFormat('M/d').format(days.last)}',
              style: const TextStyle(fontSize: 12, color: sub)),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_hm(total), key: const Key('weekTotal'), style: const TextStyle(fontSize: 26, color: inkColor, fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          if (lastWeek > 0 || total > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                diff == 0 ? '지난주와 같아요' : '지난주보다 ${diff > 0 ? '+' : '-'}${_hm(diff.abs())}',
                style: TextStyle(fontSize: 13, color: diff >= 0 ? const Color(0xFF3E8E4A) : sub),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _stat('많이 한 활동', top == null ? '-' : top.label, top == null ? null : categoryColors[top]),
          _stat('목표 달성', '$goalDays일', null),
          _stat('연속 출석', '${c.streak}일', null),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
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
            Expanded(child: Text(name.isEmpty ? line : '$name: $line', style: const TextStyle(fontSize: 13, color: inkColor))),
          ]),
        ],
      ]),
    );
  }

  Widget _stat(String label, String value, Color? dot) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFF6EEDD), borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
            const SizedBox(height: 2),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (dot != null)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(color: dot, border: Border.all(color: inkColor, width: 1.5), borderRadius: BorderRadius.circular(3)),
                ),
              Text(value, style: const TextStyle(fontSize: 15, color: inkColor, fontWeight: FontWeight.bold)),
            ]),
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
      Text(DateFormat('E', 'ko').format(d),
          style: TextStyle(fontSize: 12, color: isToday ? inkColor : const Color(0xFF8A7A6A), fontWeight: isToday ? FontWeight.bold : null)),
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
  late final String _key = dayKey(widget.day);

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: widget.controller.noteOn(_key));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sessions = c.sortedSessionsOn(_key).where((s) => s.creditedMinutes > 0).toList();
    final total = sessions.fold<int>(0, (a, s) => a + s.creditedMinutes);
    final stamped = c.state.stamps.contains(_key);
    final vacation = c.state.vacations.contains(_key);
    final species = c.state.species;
    final t = Theme.of(context).textTheme;
    final hm = DateFormat('HH:mm');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(DateFormat('M월 d일 EEEE', 'ko').format(widget.day),
              textAlign: TextAlign.center, style: t.titleLarge),
          const SizedBox(height: 4),
          Text(
            stamped
                ? '출석 도장 쾅! · 씨앗 ${sessions.fold<int>(0, (a, s) => a + s.seeds)}개'
                : vacation
                    ? '쉬어 가는 휴가였어요'
                    : '기록이 없는 날이에요',
            textAlign: TextAlign.center,
            style: t.bodyMedium,
          ),
          const SizedBox(height: 8),
          if (species != null)
            Center(
              child: DayClock(
                parts: clockPartsOn(c, _key),
                nowHour: _key == c.todayKey ? hourNowOf(c.clock()) : null,
                species: species,
                stage: c.stage,
                label: _hm(total),
                sublabel: '하루 기록',
                size: 200,
              ),
            ),
          const SizedBox(height: 8),
          for (final s in sessions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: categoryColors[c.taskById(s.taskId)?.category ?? TaskCategory.life],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(c.taskById(s.taskId)?.title ?? '지운 할 일', style: t.bodyLarge)),
                Text('${hm.format(s.start)}–${hm.format(s.end)}', style: t.bodySmall),
                SizedBox(
                  width: 52,
                  child: Text('${s.creditedMinutes}분', textAlign: TextAlign.right, style: t.bodyLarge),
                ),
              ]),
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
              child: Text('🍑 $f', style: t.bodyMedium),
            ),
          ],
          const SizedBox(height: 12),
          Text('한 줄 일기', style: t.titleSmall),
          const SizedBox(height: 6),
          TextField(
            key: const Key('noteField'),
            controller: _note,
            maxLength: 100,
            decoration: const InputDecoration(
              hintText: '오늘은 어땠나요?',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          Row(children: [
            TextButton(
              onPressed: () async {
                final ok = await c.toggleVacation(widget.day);
                if (!context.mounted) return;
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('이번 달 휴가를 다 썼어요.')),
                  );
                }
                setState(() {});
              },
              child: Text(vacation ? '휴가 취소' : '휴가로 지정'),
            ),
            const Spacer(),
            FilledButton(
              key: const Key('saveNote'),
              onPressed: () async {
                await c.setNote(_key, _note.text);
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('저장'),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// 하루 마감 열매에서 나온 글귀 모음.
class _FortuneBox extends StatelessWidget {
  const _FortuneBox({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final log = controller.fortuneLog;
    return Card(
      key: const Key('fortuneBox'),
      color: const Color(0xFFFFFBF2),
      child: ListTile(
        leading: const Text('🍑', style: TextStyle(fontSize: 24)),
        title: const Text('모은 열매 글귀'),
        subtitle: Text(log.isEmpty ? '하루를 마감하면 열매가 열려요' : '${log.length}개 · ${log.first.$2}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: log.isEmpty
            ? () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('아직 모은 글귀가 없어요. 오늘 하루를 마감하면 첫 열매가 열려요!')))
            : () => showModalBottomSheet(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  backgroundColor: const Color(0xFFFFFBF2),
                  builder: (ctx) => DraggableScrollableSheet(
                    expand: false,
                    initialChildSize: 0.7,
                    builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                      Text('모은 열매 글귀 ${log.length}개', style: Theme.of(ctx).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final (d, f) in log)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(d.replaceAll('-', '.'), style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A6A))),
                            Text(f, style: const TextStyle(fontSize: 15, height: 1.4)),
                          ]),
                        ),
                    ]),
                  ),
                ),
      ),
    );
  }
}

/// 달력 칸용 짧은 시간(40분, 3:10).
String _short(int m) => m < 60 ? '$m분' : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
