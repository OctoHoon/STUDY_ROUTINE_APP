import '../../l10n/tr.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../sfx.dart';
import '../widgets/currency.dart';
import '../widgets/day_clock.dart' show categoryColors;
import '../widgets/fortune_fruit.dart';
import '../widgets/pet_sprite.dart';
import '../widgets/pet_stamp.dart';
import 'evolve_scene.dart';

/// 하루 마감: 캐릭터가 오늘 어땠는지 묻고, 한 줄 일기(비워도 됨)를 남기면 출석 도장을 찍는다.
Future<void> showDayCloseSheet(BuildContext context, AppController c) async {
  SfxPlayer.play(Sfx.tap);
  // 낮에 목표도 못 채웠는데 도장을 찍으려 하면 한 번 묻는다(실수로 일찍 닫지 않게).
  final h = c.clock().hour;
  if (c.canStampToday && h >= 4 && h < 18 && !c.goalMetOn(c.todayKey)) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('earlyCloseDialog'),
        title: Text(tr('아직 낮인데 마감할까요?')),
        content: Text(keepWords(tr('마감해도 오늘 기록은 계속 쌓여요.\n저녁에 마감하면 하루를 다 담을 수 있어요.'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('나중에'))),
          FilledButton(
              key: const Key('earlyCloseOk'), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('지금 마감'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFFFFFBF2),
    builder: (_) => _DayCloseSheet(controller: c, parent: context),
  );
}

/// 저장 단추를 안 누르고 창을 내려도 쓰던 일기는 남긴다. 창이 다 닫힌 뒤에 적는다.
void keepNoteDraft(AppController c, String day, String text) {
  if (text.trim() == c.noteOn(day)) return;
  scheduleMicrotask(() => c.setNote(day, text));
}

class _DayCloseSheet extends StatefulWidget {
  const _DayCloseSheet({required this.controller, required this.parent});
  final AppController controller;
  final BuildContext parent;

  @override
  State<_DayCloseSheet> createState() => _DayCloseSheetState();
}

class _DayCloseSheetState extends State<_DayCloseSheet> {
  late final TextEditingController _note =
      TextEditingController(text: widget.controller.noteOn(widget.controller.todayKey));

  /// 창을 연 날. 쓰는 사이 새벽 4시가 지나도 일기는 이날 것이다.
  late final String _day;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _day = widget.controller.todayKey;
  }

  Future<void> _submit(String pet) async {
    if (_closing) return; // 두 번 눌러도 한 번만
    _closing = true;
    final c = widget.controller;
    final nav = Navigator.of(context);
    if (c.todayKey != _day) {
      // 쓰는 사이 하루가 넘어갔다. 일기는 그날에 남기고, 그날 도장은 잊은 날처럼 대신 찍어 알린다.
      await c.setNote(_day, _note.text);
      c.checkDayChange();
      if (mounted) nav.pop();
      return;
    }
    final r = await c.closeDay(note: _note.text);
    if (mounted) nav.pop();
    if (r == null || !widget.parent.mounted) {
      SfxPlayer.play(Sfx.tap);
      return;
    }
    await showStampCelebration(widget.parent, pet, r,
        note: r.stamped ? null : tr('오늘 할 일 모두 달성!'),
        stamps: c.state.stamps, vacations: c.state.vacations);
    // 마감 선물: 열매 속 한 줄. 하루에 하나라 마감 뒤 보너스만 받을 때는 또 주지 않는다.
    if (r.stamped) {
      final f = await c.takeFortune(r.day);
      if (widget.parent.mounted) await showFortuneFruit(widget.parent, f);
    }
    if (r.evolved && widget.parent.mounted) await _showEvolved(widget.parent, c, r);
  }

  @override
  void dispose() {
    keepNoteDraft(widget.controller, _day, _note.text);
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final today = c.todayKey;
    final rows = [for (final t in c.tasksToday) (t, c.taskCreditedToday(t.id))];
    final undone = rows.where((r) => !c.taskDoneToday(r.$1.id)).toList();
    // 할 일이 체크만 하는 것뿐인 날.
    final checks = c.checkOnlyToday ? c.checkCountToday : null;
    final gave = c.state.feedbackDays.contains(today);
    final stamped = c.state.stamps.contains(today);
    final canStamp = c.canStampToday;
    final perfect = c.perfectReadyToday;
    final species = c.state.species!;
    final pet = petStageAsset(species, c.stage);
    final ask = stamped && perfect != null
        ? tr('할 일을 모두 해냈구나! 약속한 보너스 받아 줘.')
        : stamped
        ? tr('오늘 도장은 이미 찍었어! 일기는 고쳐도 되고, 지금부터 하는 기록도 오늘에 계속 쌓여.')
        : canStamp
            ? checks != null && checks.$1 == checks.$2
                ? tr('오늘 할 일을 모두 챙겼네! 한 줄 남기고 도장 찍자!')
                : checks != null
                    ? tr('오늘 {p0} 했어! 한 줄 남기고 도장 찍자!', {'p0': fmtHm(c.creditedToday)})
                    : _praise(c.goalCreditedToday, c.todayGoalMinutes)
            : checks != null
            ? tr('체크할 일이 {p0}개 남았어. 모두 체크하면 도장 찍을 수 있어!', {'p0': checks.$2 - checks.$1})
            : tr('오늘은 아직 기록이 없네. 5분만 해도 도장 찍을 수 있어!');
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            PixelImage(pet, size: 64),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                key: const Key('closeAsk'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: inkColor, width: 2),
                ),
                child: Text(keepWords(ask), style: const TextStyle(fontSize: 14, color: inkColor)),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Text(
              checks != null && c.creditedToday == 0
                  ? tr('오늘 체크 {p0}{p1}', {'p0': '${checks.$1}/${checks.$2}', 'p1': c.streak > 0 ? tr(' · 연속 출석 {p0}일', {'p0': c.streak}) : ''})
                  : tr('오늘 기록 {p0}{p1}', {'p0': fmtHm(c.creditedToday), 'p1': c.streak > 0 ? tr(' · 연속 출석 {p0}일', {'p0': c.streak}) : ''}),
              style: const TextStyle(fontSize: 13, color: Color(0xFF6F6152))),
          for (final (t, m) in rows)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              minLeadingWidth: 0,
              leading: Container(
                width: 6,
                height: 22,
                decoration: BoxDecoration(color: categoryColors[t.category], borderRadius: BorderRadius.circular(3)),
              ),
              title: Text(t.title),
              trailing: Text(t.check ? (c.checkedToday(t.id) ? tr('체크했어요 ✓') : tr('아직이에요')) : '${fmtHm(m)} / ${fmtHm(t.targetMinutes)}${c.taskDoneToday(t.id) ? ' ✓' : ''}'),
            ),
          if (perfect != null)
            Container(
              key: const Key('perfectReady'),
              margin: const EdgeInsets.only(top: 4, bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0C2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: inkColor, width: 2),
              ),
              child: Text(
                  keepWords(tr('오늘 할 일 모두 달성! 보너스 씨앗 {p0}{p1}',
                      {'p0': perfect.$1, 'p1': c.grownUp ? '' : tr(' · 햇살 {p0}', {'p0': perfect.$2})})),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: inkColor, fontWeight: FontWeight.bold)),
            ),
          const SizedBox(height: 4),
          TextField(
            key: const Key('closeNote'),
            controller: _note,
            maxLength: 100,
            decoration: InputDecoration(
              hintText: tr('한 줄 일기 (비워도 돼요)'),
              hintMaxLines: 2,
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (undone.isNotEmpty && !gave && !canStamp)
            OutlinedButton(
              onPressed: () async {
                SfxPlayer.play(Sfx.tap);
                await c.giveFeedbackToday();
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(tr('오늘은 다 못 했어요')),
            ),
          if (gave) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('💬 ${c.mood.line}')),
          const SizedBox(height: 4),
          FilledButton.icon(
            key: const Key('stampButton'),
            // 빨간 도장색은 도장을 찍을 때만. 일기만 저장할 땐 평범한 노란 단추(12-22 점검: 빨간 '일기 저장'이 경고처럼 보임).
            style: canStamp
                ? FilledButton.styleFrom(backgroundColor: stampInk, padding: const EdgeInsets.symmetric(vertical: 14))
                : FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC533), foregroundColor: inkColor, padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: () => _submit(pet),
            icon: Icon(canStamp ? Icons.approval : Icons.edit_note),
            label: Text(canStamp ? tr('도장 찍기') : perfect != null ? tr('보너스 받기') : tr('일기 저장'), style: const TextStyle(fontSize: 16)),
          ),
        ]),
      ),
    );
  }
}

/// 목표 대비 반응: 모자라도 한 만큼 칭찬하고, 넘치면 축하, 2배 넘으면 걱정해 준다.
String _praise(int done, int goal) {
  if (done >= goal * 2) return tr('목표의 두 배나 했어! 대단하지만 무리하지 마. 한 줄 남기고 푹 쉬자.');
  if (done >= goal) return tr('목표 달성! 신난다! 오늘 어땠어? 한 줄 남기고 도장 찍자!');
  return tr('오늘 {p0} 했어! 목표까지 {p1} 남았지만 한 만큼 잘한 거야. 오늘 어땠어?', {'p0': fmtHm(done), 'p1': fmtHm(goal - done)});
}

/// 마감 보너스 햇살로 자랐으면 진화 장면을 보여 준다.
Future<void> _showEvolved(BuildContext context, AppController c, StampResult r) {
  final sp = c.state.species!;
  return showEvolveScene(context, species: sp, from: r.stageBefore, to: r.stageAfter, name: c.state.petName ?? sp.defaultPetName);
}

/// 도장이 "쾅" 내려찍히고 연속 출석을 크게 보여 준다. 고비(3·7·14·30…일)에는 더 크게 축하한다.
/// [stamps]를 주면 이번 주(도장 찍은 날까지 7일) 출석 칸을 함께 보여 준다.
Future<void> showStampCelebration(BuildContext context, String petAsset, StampResult r,
    {String? note, Set<String>? stamps, Set<String>? vacations, bool late = false, bool broken = false}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('도장'),
    barrierColor: Colors.black45,
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (ctx, _, _) =>
        _StampCelebration(petAsset: petAsset, result: r, note: note, stamps: stamps, vacations: vacations, late: late, broken: broken),
  );
}

class _StampCelebration extends StatefulWidget {
  const _StampCelebration({required this.petAsset, required this.result, this.note, this.stamps, this.vacations, this.late = false, this.broken = false});
  final String petAsset;
  final StampResult result;
  final String? note;
  final Set<String>? stamps;
  final Set<String>? vacations;

  /// 지난 날 도장을 뒤늦게 찍었나.
  final bool late;

  /// 그 뒤로 연속이 끊겼나.
  final bool broken;

  @override
  State<_StampCelebration> createState() => _StampCelebrationState();
}

class _StampCelebrationState extends State<_StampCelebration> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  Timer? _thud, _cheer;

  @override
  void initState() {
    super.initState();
    _thud = Timer(const Duration(milliseconds: 330), () => SfxPlayer.play(Sfx.stamp));
    _cheer = Timer(const Duration(milliseconds: 800),
        () => SfxPlayer.play(widget.result.milestone ? Sfx.cheer : Sfx.seed));
  }

  @override
  void dispose() {
    _thud?.cancel();
    _cheer?.cancel();
    _a.dispose();
    super.dispose();
  }

  String get _cheerLine {
    final n = widget.result.streak;
    if (widget.broken) return tr('오늘부터 다시 1일째, 가볍게 시작하자!');
    if (widget.result.milestone) {
      return switch (n) {
        3 => tr('3일 연속! 습관이 싹트고 있어!'),
        7 => tr('일주일 연속! 정말 대단해!'),
        14 => tr('2주 연속! 이제 진짜 습관이야!'),
        30 => tr('한 달 연속!! 최고야!'),
        365 => tr('1년 연속!! 우리 정말 해냈어!'),
        _ => tr('{p0}일 연속!! 믿을 수 없어!', {'p0': n}),
      };
    }
    if (widget.late) return tr('오늘도 이어 가자!');
    return n <= 1 ? tr('오늘도 잘했어! 내일 또 만나!') : tr('내일도 이어 가자!');
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    return Center(
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, _) {
          final t = _a.value;
          // 0~0.24: 위에서 크게 내려옴, 0.24~0.34: 눌렸다 튀어 오름, 이후 글자가 나타남.
          final drop = Curves.easeIn.transform((t / 0.24).clamp(0, 1));
          final squash = t < 0.24 ? 1.0 : 1 - 0.12 * (1 - ((t - 0.24) / 0.1).clamp(0, 1));
          final scale = (2.6 - 1.6 * drop) * squash;
          final text = ((t - 0.4) / 0.25).clamp(0.0, 1.0);
          return Material(
            color: Colors.transparent,
            // 글자를 키우면 카드가 화면보다 길어질 수 있어 카드만 밀어 보고, 닫는 단추는 늘 화면 안에 둔다.
            child: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: SingleChildScrollView(
              clipBehavior: Clip.none,
              padding: const EdgeInsets.all(12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(
                opacity: drop.clamp(0.2, 1.0),
                child: Transform.scale(scale: scale, child: PetStamp(asset: widget.petAsset, turn: -0.06, size: 130)),
              ),
              const SizedBox(height: 24),
              Opacity(
                opacity: text,
                child: Transform.translate(
                  offset: Offset(0, 16 * (1 - text)),
                  child: Container(
                    key: const Key('streakCard'),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBF2),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: inkColor, width: 3),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(keepWords(widget.note ?? tr('출석 도장 쾅!')), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: stampInk)),
                      const SizedBox(height: 4),
                      Text(widget.broken ? tr('그날까지 연속 {p0}일', {'p0': r.streak}) : tr('연속 출석 {p0}일째', {'p0': r.streak}),
                          textAlign: TextAlign.center,
                          // 이미 큰 글이라 기기 글자 크기는 조금만 따른다.
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                          style: TextStyle(
                              fontSize: r.milestone ? 34 : 28, color: inkColor, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(keepWords(_cheerLine), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: inkColor)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        CurrencyChip(icon: seedIcon, value: r.totalSeeds, label: tr('씨앗'), prefix: '+'),
                        if (r.totalSunshine > 0) CurrencyChip(icon: sunIcon, value: r.totalSunshine, label: tr('햇살'), prefix: '+'),
                      ]),
                      if (r.streakSeeds > 0) ...[
                        const SizedBox(height: 4),
                        Text(tr('(연속 보너스 {p0} 포함)', {'p0': r.streakSeeds}),
                            style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                      ],
                      if (r.perfectSeeds > 0) ...[
                        const SizedBox(height: 4),
                        Text(tr('할 일 모두 달성 보너스 {p0} 포함', {'p0': r.perfectSeeds}),
                            key: const Key('perfectPaid'), style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
                      ],
                      if (widget.stamps != null) ...[
                        const SizedBox(height: 12),
                        FittedBox(fit: BoxFit.scaleDown, child: _WeekStrip(day: r.day, stamps: widget.stamps!, vacations: widget.vacations ?? const {}, pop: t)),
                      ],
                      if (!widget.broken && Rules.streakMilestones.keys.any((m) => m > r.streak)) ...[
                        const SizedBox(height: 8),
                        Builder(builder: (_) {
                          final next = Rules.streakMilestones.keys.firstWhere((m) => m > r.streak);
                          return Text(keepWords(tr('{p0}일 더 이어 가면 {p1}일 선물 씨앗 +{p2}', {'p0': next - r.streak, 'p1': next, 'p2': Rules.streakMilestones[next]})),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152)));
                        }),
                      ],
                    ]),
                  ),
                ),
              ),
            ]))),
              const SizedBox(height: 4),
              Opacity(
                opacity: ((t - 0.6) / 0.2).clamp(0.0, 1.0),
                child: FilledButton(
                  key: const Key('stampOk'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFC533),
                    foregroundColor: inkColor,
                    side: const BorderSide(color: inkColor, width: 2),
                  ),
                  onPressed: t > 0.6 ? () => Navigator.of(context).pop() : null,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                      child: Text(tr('좋아!'), style: TextStyle(fontSize: 16))),
                ),
              ),
              const SizedBox(height: 12),
            ])),
          );
        },
      ),
    );
  }
}


/// 이번 주 출석 칸: 도장 찍은 날까지 7일. 찍은 날은 빨간 도장, 휴가는 달, 오늘 칸은 마지막에 쾅.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.day, required this.stamps, required this.vacations, required this.pop});
  final String day;
  final Set<String> stamps;
  final Set<String> vacations;
  final double pop;

  @override
  Widget build(BuildContext context) {
    final names = [tr('월'), tr('화'), tr('수'), tr('목'), tr('금'), tr('토'), tr('일')];
    final d0 = DateTime.parse(day);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 6; i >= 0; i--)
        Builder(builder: (_) {
          final d = addDays(d0, -i);
          final k = dayKey(d);
          final today = i == 0;
          final on = stamps.contains(k) || today;
          final vac = !on && vacations.contains(k);
          // 오늘 칸은 카드가 나온 뒤 크게 찍힌다.
          final s = today ? (pop < 0.7 ? 0.0 : Curves.elasticOut.transform(((pop - 0.7) / 0.3).clamp(0.0, 1.0))) : 1.0;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFFFFFF),
                  border: Border.all(color: today ? inkColor : const Color(0xFFD9CDB8), width: today ? 2 : 1.5),
                ),
                child: Center(
                  child: on
                      ? Transform.scale(
                          scale: s,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: stampInk, width: 2.5),
                            ),
                            child: const Icon(Icons.check, size: 14, color: stampInk),
                          ),
                        )
                      : vac
                          ? const Icon(Icons.nightlight_round, size: 14, color: Color(0xFFB9A8E0))
                          : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(names[d.weekday - 1],
                  style: TextStyle(fontSize: 12, color: today ? inkColor : const Color(0xFF6F6152))),
            ]),
          );
        }),
    ]);
  }
}
