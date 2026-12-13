import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart';
import '../widgets/pet_sprite.dart';

const _stampInk = Color(0xFFD9534F);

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
        .where((s) => dayKey(s.end).startsWith('$prefix-'))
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
        Text('도장 $stampCount개 · ${_hm(monthMinutes)} · 휴가 ${c.vacationsUsedInMonth(month)}/${Rules.vacationDaysPerMonth}일',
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
        Text('최근 7일', style: t.titleMedium),
        const SizedBox(height: 8),
        for (var i = 6; i >= 0; i--) _weekRow(context, c, now.subtract(Duration(days: i))),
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
                    fontSize: 11,
                    color: future ? Colors.black26 : Colors.black54,
                    fontWeight: isToday ? FontWeight.bold : null)),
          ),
          if (stamped && species != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _Stamp(
                  asset: petStageAsset(species, c.stage),
                  // 날짜마다 조금씩 다르게 기울여 손으로 찍은 느낌.
                  turn: ((d.day * 37) % 21 - 10) / 100,
                ),
              ),
            )
          else if (vacation)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('휴가', style: TextStyle(fontSize: 11, color: Color(0xFF5B7FB8))),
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

  Widget _weekRow(BuildContext context, AppController c, DateTime d) {
    final k = dayKey(d);
    final byCat = <TaskCategory, int>{};
    for (final s in c.sessionsOn(k)) {
      final cat = c.taskById(s.taskId)?.category ?? TaskCategory.life;
      byCat[cat] = (byCat[cat] ?? 0) + s.creditedMinutes;
    }
    final total = byCat.values.fold(0, (a, b) => a + b);
    const maxMin = 300.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 60, child: Text(DateFormat('M/d E', 'ko').format(d), style: const TextStyle(fontSize: 12))),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Container(
                height: 14,
                color: const Color(0xFFF1E9DA),
                child: Row(children: [
                  for (final cat in TaskCategory.values)
                    if ((byCat[cat] ?? 0) > 0)
                      Container(
                        width: box.maxWidth * ((byCat[cat]! / maxMin).clamp(0.0, 1.0)),
                        color: categoryColors[cat],
                      ),
                ]),
              ),
            );
          }),
        ),
        SizedBox(width: 52, child: Text('$total분', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
      ]),
    );
  }
}

String _hm(int minutes) {
  if (minutes < 60) return '$minutes분';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h시간' : '$h시간 $m분';
}

/// 빨간 인주로 찍은 펫 얼굴 도장.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.asset, required this.turn});
  final String asset;
  final double turn;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: turn * math.pi,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _stampInk.withValues(alpha: 0.08),
          border: Border.all(color: _stampInk.withValues(alpha: 0.75), width: 2),
        ),
        alignment: Alignment.center,
        child: PixelImage(asset, size: 30),
      ),
    );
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
                parts: [for (final (cat, m) in c.segmentsOn(_key)) ClockPart(m.toDouble(), cat)],
                goalMinutes: c.todayGoalMinutes,
                label: _hm(total),
                sublabel: '하루 기록',
                petAsset: petStageAsset(species, c.stage),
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
