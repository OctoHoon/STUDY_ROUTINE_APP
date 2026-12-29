import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../l10n/tr.dart';
import '../widgets/pet_sprite.dart';
import 'day_close_sheet.dart';
import 'evolve_scene.dart';

/// 마감을 잊은 날에 대신 찍은 도장을 알리는 한 줄. 하루뿐이면 어느 날인지 말해 준다.
String missedStampNote(List<StampResult> missed, String today) {
  final days = {for (final r in missed) if (r.stamped) r.day}.toList()..sort();
  if (days.isEmpty) return tr('지난 할 일을 모두 해서 보너스를 넣어 뒀어!');
  if (days.length > 1) return tr('마감을 깜빡한 {p0}일에 도장 찍어 뒀어!', {'p0': days.length});
  final d = DateTime.parse(days.single), t = DateTime.parse(today);
  if (dayKey(DateTime(t.year, t.month, t.day - 1)) == days.single) return tr('어제 마감을 깜빡했지? 도장 찍어 뒀어!');
  return tr('{p0} 마감을 깜빡했지? 그날 도장 찍어 뒀어!', {'p0': DateFormat(tr('M월 d일'), appLang.name).format(d)});
}

/// 마감을 잊은 지난 날에 대신 찍어 둔 도장이 있으면 한 번 알려 준다.
Future<void> showMissedStamps(BuildContext context, AppController c) async {
  final missed = c.autoStamped;
  final sp = c.state.species;
  if (missed.isEmpty || sp == null) return;
  c.autoStamped = [];
  final from = missed.first.stageBefore, to = missed.last.stageAfter;
  int sum(int Function(StampResult) f) => missed.fold(0, (a, r) => a + f(r));
  final last = missed.reduce((a, b) => b.day.compareTo(a.day) >= 0 ? b : a);
  // 여러 날을 한꺼번에 찍었으면 받은 것도 모두 더해 보여 준다.
  final all = StampResult(
    day: last.day,
    streak: last.streak,
    stamped: missed.any((r) => r.stamped),
    stageBefore: from,
    stageAfter: to,
    attendanceSeeds: sum((r) => r.attendanceSeeds),
    streakSeeds: sum((r) => r.streakSeeds),
    perfectSeeds: sum((r) => r.perfectSeeds),
    perfectSunshine: sum((r) => r.perfectSunshine),
    totalSunshine: sum((r) => r.totalSunshine),
  );
  await showStampCelebration(context, petStageAsset(sp, c.stage), all,
      note: missedStampNote(missed, c.todayKey),
      stamps: c.state.stamps,
      vacations: c.state.vacations,
      late: true,
      // 그 뒤로 빈 날이 있어 연속이 끊겼으면 '이어 가자' 대신 새로 시작하자고 한다.
      broken: c.streak == 0);
  if (to > from && context.mounted) {
    await showEvolveScene(context, species: sp, from: from, to: to, name: c.state.petName ?? sp.defaultPetName);
  }
}
