import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../../l10n/tr.dart';
import '../keep_words.dart';
import 'currency.dart';
import 'day_clock.dart' show categoryColors;
import 'pet_sprite.dart';

/// 켜 둔 기록을 어떻게 할지 고른 답.
sealed class CheckInAnswer {
  const CheckInAnswer();
}

/// 아직 하고 있다.
class CheckInKeep extends CheckInAnswer {
  const CheckInKeep();
}

/// 집중한 [minutes]분만 남기고 끝낸다.
class CheckInEnd extends CheckInAnswer {
  const CheckInEnd(this.minutes);
  final int minutes;
}

/// 기록을 버린다.
class CheckInDiscard extends CheckInAnswer {
  const CheckInDiscard();
}

/// 처음 골라 둘 시간: 오늘 목표까지 남은 만큼. 목표를 이미 채웠거나 없으면 3시간까지.
int checkInDefaultMinutes({required int elapsed, required int target, required int doneBefore}) {
  final left = target - doneBefore;
  return math.min(elapsed, left >= Rules.minCreditedMinutes ? left : Rules.sessionCheckMinutes);
}

/// 타이머를 켜 둔 채 오래 지났을 때: 탓하지 않고 얼마나 했는지만 묻는다(12-29 사용자, 예전엔 '50시간째 기록 중이에요').
Future<CheckInAnswer?> showCheckIn(BuildContext context, AppController c) => showDialog<CheckInAnswer>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(canPop: false, child: _CheckInDialog(c: c)),
    );

class _CheckInDialog extends StatefulWidget {
  const _CheckInDialog({required this.c});
  final AppController c;

  @override
  State<_CheckInDialog> createState() => _CheckInDialogState();
}

class _CheckInDialogState extends State<_CheckInDialog> {
  late final ActiveSession _a = widget.c.state.active!;
  late final TaskItem? _task = widget.c.taskById(_a.taskId);

  /// 고를 수 있는 가장 긴 시간(집중한 시간, 하루 한도 안).
  late final int _max = math.min(widget.c.activeElapsed.inMinutes, Rules.dailyCapMinutes);
  late final bool _onBreak = widget.c.onBreak;
  late final bool _forgotten = widget.c.activeForgotten;
  late int _minutes = _onBreak
      ? _max
      : checkInDefaultMinutes(
          elapsed: _max,
          target: _task?.targetMinutes ?? 0,
          doneBefore: _task == null ? 0 : widget.c.taskCreditedOn(logicalDayKey(_a.start), _task.id),
        );

  bool get _tooShort => _max < Rules.minCreditedMinutes;

  /// 켠 때: 오늘이면 시각만, 어제면 '어제', 더 지났으면 날짜까지.
  String get _when {
    final c = widget.c;
    final t = fmtClock(_a.start.hour, _a.start.minute);
    final day = logicalDayKey(_a.start);
    if (day == c.todayKey) return tr('오늘 {p0}', {'p0': t});
    final gap = daysBetween(DateTime.parse(day), DateTime.parse(c.todayKey));
    if (gap == 1) return tr('어제 {p0}', {'p0': t});
    return tr('날짜::{p0} {p1}', {'p0': DateFormat(tr('M월 d일'), appLang.name).format(DateTime.parse(day)), 'p1': t});
  }

  void _set(int m) => setState(() => _minutes = m.clamp(Rules.minCreditedMinutes, _max));

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final name = _task?.title ?? tr('기록');
    final species = c.state.species;
    final color = categoryColors[_task?.category ?? TaskCategory.life]!;
    final end = _tooShort ? null : c.activeEndAt(_minutes);
    return AlertDialog(
      key: const Key('checkIn'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      contentPadding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (species != null) Center(child: PixelImage(petStageAsset(species, c.stage), size: 72)),
          const SizedBox(height: 8),
          Text(
            keepWords(_forgotten ? tr('기록이 켜진 채로 있었어요') : _onBreak ? tr('아직 쉬고 있나요?') : tr('아직 하고 있나요?')),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: inkColor),
          ),
          const SizedBox(height: 6),
          Text(
            keepWords(_tooShort
                ? tr('{p0}에 켠 \'{p1}\' 기록이에요. {p2}분이 안 돼서 남길 시간이 없어요.', {'p0': _when, 'p1': name, 'p2': Rules.minCreditedMinutes})
                : _forgotten
                    ? tr('{p0}에 켠 \'{p1}\' 기록이에요. 괜찮아요, 한 만큼만 남기면 돼요.', {'p0': _when, 'p1': name})
                    : tr('{p0}에 켠 \'{p1}\' 기록이에요.', {'p0': _when, 'p1': name})),
            key: const Key('checkInWhen'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B5D50)),
          ),
          if (!_tooShort) ...[
            const SizedBox(height: 14),
            Text(tr('얼마나 했나요?'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152))),
            Row(children: [
              IconButton(
                key: const Key('checkInMinus'),
                tooltip: tr('5분 줄이기'),
                onPressed: _minutes <= Rules.minCreditedMinutes ? null : () => _set(_minutes % 5 == 0 ? _minutes - 5 : _minutes - _minutes % 5),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(fmtHm(_minutes),
                      key: const Key('checkInMinutes'),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: inkColor)),
                ),
              ),
              IconButton(
                key: const Key('checkInPlus'),
                tooltip: tr('5분 늘리기'),
                onPressed: _minutes >= _max ? null : () => _set(_minutes - _minutes % 5 + 5),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            if (_max >= 15)
              Slider(
                key: const Key('checkInSlider'),
                value: _minutes.toDouble(),
                min: Rules.minCreditedMinutes.toDouble(),
                max: _max.toDouble(),
                activeColor: color,
                semanticFormatterCallback: (v) => fmtHm(v.round()),
                // 5분 단위로 맞추되 끝까지 밀면 켜 둔 시간 그대로.
                onChanged: (v) => _set(v >= _max - 2 ? _max : (v / 5).round() * 5),
              ),
            Text(
              '${fmtClock(_a.start.hour, _a.start.minute)} – ${fmtClock(end!.hour, end.minute)}',
              key: const Key('checkInRange'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152)),
            ),
          ],
          const SizedBox(height: 14),
          if (!_tooShort)
            FilledButton(
              key: const Key('checkInEnd'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFD24A),
                foregroundColor: inkColor,
                side: const BorderSide(color: inkColor, width: 2),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => Navigator.pop(context, CheckInEnd(_minutes)),
              child: Text(tr('이만큼 남기기'), style: const TextStyle(fontSize: 16)),
            ),
          if (!_forgotten) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('checkInKeep'),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: inkColor, width: 2), padding: const EdgeInsets.symmetric(vertical: 12)),
              onPressed: () => Navigator.pop(context, const CheckInKeep()),
              child: Text(_onBreak ? tr('이어서 하기') : tr('계속 하는 중'), style: const TextStyle(fontSize: 15, color: inkColor)),
            ),
          ],
          TextButton(
            key: const Key('checkInDiscard'),
            onPressed: () => Navigator.pop(context, const CheckInDiscard()),
            child: Text(_tooShort ? tr('기록 지우기') : tr('안 했어요, 기록 지우기'), style: const TextStyle(color: Color(0xFF6F6152))),
          ),
        ]),
      ),
    );
  }
}
