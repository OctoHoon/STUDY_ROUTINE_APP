import '../keep_words.dart';
import '../../data/analytics.dart';
import '../../l10n/tr.dart';
import 'package:flutter/material.dart';

import 'egg_arrival.dart';

import '../../domain/events.dart';
import '../../domain/fortunes.dart';
import '../widgets/fortune_fruit.dart';

import 'evolve_scene.dart';
import 'goal_achieved.dart';

import '../../data/app_controller.dart';
import '../../domain/branch.dart';
import '../../domain/models.dart';
import '../../domain/species.dart';
import '../widgets/pet_sprite.dart';

/// 시험용 탭: 종·단계 바꾸기, 씨앗 넣기, 가구 모두 갖기. ?test=1 로 연 사람에게만 보인다.
class TestScreen extends StatelessWidget {
  const TestScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final st = c.state;
    final sp = st.species!;
    final t = Theme.of(context).textTheme;
    void done(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1200)));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('시험용'), style: t.headlineSmall),
      Text(tr('이 탭은 주소 뒤에 ?test=1 을 붙여 연 기기에서만 보여요.'), style: t.bodySmall),
      const SizedBox(height: 8),
      // 앱이 아는 시각 바꾸기(잠·음악·하늘·말풍선이 모두 따라감). 앱을 다시 열면 실제 시각으로 돌아간다.
      Text(tr('앱 시각 (시험용)'), style: t.titleSmall),
      const SizedBox(height: 4),
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => SegmentedButton<int>(
          key: const Key('skyHourPick'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: -1, label: Text(tr('실제'))),
            ButtonSegment(value: 9, label: Text(tr('아침'))),
            ButtonSegment(value: 13, label: Text(tr('낮'))),
            ButtonSegment(value: 18, label: Text(tr('노을'))),
            ButtonSegment(value: 21, label: Text(tr('밤'))),
            ButtonSegment(value: 1, label: Text(tr('잘 때'))),
          ],
          selected: {c.skyHourOverride ?? -1},
          onSelectionChanged: (v) => c.setSkyHour(v.first < 0 ? null : v.first),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        OutlinedButton(
          key: const Key('previewEvolve'),
          onPressed: () {
                        final from = c.stage >= sp.lastStage ? sp.lastStage - 1 : c.stage;
            showEvolveScene(context, species: sp, from: from, to: from + 1, name: st.petName ?? sp.defaultPetName);
          },
          child: Text(tr('진화 장면 보기')),
        ),
        OutlinedButton(
          key: const Key('previewHatch'),
          onPressed: () {
                        showEvolveScene(context, species: sp, from: 0, to: 1, name: st.petName ?? sp.defaultPetName);
          },
          child: Text(tr('알 깨는 장면 보기')),
        ),
        OutlinedButton(
          key: const Key('previewEggArrival'),
          onPressed: () => showEggArrival(context, species: Species.frog, leaving: st.petName),
          child: Text(tr('알 도착 보기')),
        ),
        OutlinedButton(
          key: const Key('previewFortune'),
          onPressed: () => showFortuneFruit(context, tr(fortunes[DateTime.now().second % fortunes.length])),
          child: Text(tr('열매 글귀 보기')),
        ),
        OutlinedButton(
          key: const Key('previewGraduation'),
          onPressed: () => showGraduation(context, species: sp, stage: sp.lastStage, name: st.petName ?? sp.defaultPetName),
          child: Text(tr('졸업식 보기')),
        ),
        OutlinedButton(
          key: const Key('previewGoal'),
          onPressed: () => showGoalAchieved(context, st.goal ?? tr('매일 한 걸음')),
          child: Text(tr('목표 이룸 보기')),
        ),
        OutlinedButton(
          key: const Key('previewEvent'),
          onPressed: () => showEventGift(
              context,
              eventOn(DateTime(2027, 1, 1), birthday: '01-01', petName: st.petName ?? sp.defaultPetName)!,
              300,
              petStageAsset(sp, c.stage)),
          child: Text(tr('생일 축하 보기')),
        ),
        OutlinedButton(
          key: const Key('previewEntrance'),
          onPressed: c.debugReplayEntrance,
          child: Text(tr('입장 장면 다시(집 탭)')),
        ),
      ]),
      const SizedBox(height: 4),
      Text(tr('출석: 아래를 누른 뒤 집 화면의 "하루 마감"으로 도장을 찍어 보세요.'), style: t.bodySmall),
      Wrap(spacing: 8, children: [
        for (final n in [0, 2, 6, 13])
          OutlinedButton(
            key: Key('streak-$n'),
            onPressed: () async {
              await c.debugSetStreak(n);
              done(n == 0 ? tr('출석 기록을 비웠어요') : tr('어제까지 {p0}일 연속으로 만들었어요. 오늘 찍으면 {p1}일째', {'p0': n, 'p1': n + 1}));
            },
            child: Text(n == 0 ? tr('출석 비우기') : tr('어제까지 {p0}일 연속', {'p0': n})),
          ),
      ]),
      const SizedBox(height: 16),
      Text(tr('캐릭터'), style: t.titleMedium),
      const SizedBox(height: 8),
      for (final s in Species.values) ...[
        Text('${s.label} (${s.difficultyLabel})', style: t.bodyMedium),
        const SizedBox(height: 4),
        SizedBox(
          height: 92,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i <= s.lastStage; i++)
              GestureDetector(
                key: Key('pick-${s.name}-$i'),
                onTap: () async {
                  await c.debugSetPet(s, i);
                  done(tr('{p0} {p1}로 바꿨어요', {'p0': s.label, 'p1': s.names[i]}));
                },
                child: Container(
                  width: 72,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: sp == s && c.stage == i ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
                    border: Border.all(color: const Color(0xFFEADFCB)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    PetSprite(species: s, stage: i, size: 52),
                    Text(s.names[i], style: const TextStyle(fontSize: 11)),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
      ],
      Row(children: [
        Text(tr('진화 갈래: ')),
        DropdownButton<TaskCategory?>(
          value: st.branch,
          items: [
            DropdownMenuItem(value: null, child: Text(tr('아직 없음'))),
            for (final b in TaskCategory.values) DropdownMenuItem(value: b, child: Text(b.branchLabel)),
          ],
          onChanged: (b) => c.debugSetBranch(b),
        ),
      ]),
      Text(tr('햇살 {p0}', {'p0': st.sunshine}), style: t.bodySmall),
      const Divider(height: 32),
      Text(tr('상점'), style: t.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton(
          key: const Key('addSeeds'),
          onPressed: () async {
            await c.debugAddSeeds(10000);
            done(tr('씨앗 10,000개를 넣었어요'));
          },
          child: Text(tr('씨앗 +10,000')),
        ),
        FilledButton(
          key: const Key('ownAll'),
          onPressed: () async {
            await c.debugOwnAll();
            done(tr('가구를 모두 가졌어요. 꾸미기에서 놓아 보세요'));
          },
          child: Text(tr('가구 모두 갖기')),
        ),
        OutlinedButton(
          onPressed: () async {
            await c.debugResetRoom();
            done(tr('방을 처음 상태로 되돌렸어요'));
          },
          child: Text(tr('방 처음으로')),
        ),
      ]),
      Text(tr('씨앗 {p0}개', {'p0': st.seeds}), style: t.bodySmall),
      const Divider(height: 32),
      const _AnalyticsPanel(key: Key('analyticsPanel')),
      const Divider(height: 32),
      OutlinedButton(
        onPressed: () => c.setTestMode(false),
        child: Text(tr('시험용 탭 끄기')),
      ),
    ]);
  }
}

/// 사용 기록·오류 보기(시험용). 출시 뒤엔 같은 사건이 Firebase로 간다.
class _AnalyticsPanel extends StatefulWidget {
  const _AnalyticsPanel({super.key});

  @override
  State<_AnalyticsPanel> createState() => _AnalyticsPanelState();
}

class _AnalyticsPanelState extends State<_AnalyticsPanel> {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final counts = Analytics.counts().entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final last = Analytics.recent.reversed.take(30).toList();
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(tr('사용 기록 (기기 안, 최근 {p0}개)', {'p0': Analytics.recent.length}), style: t.titleSmall)),
        TextButton(onPressed: () => setState(() {}), child: Text(tr('새로고침'))),
        TextButton(
          onPressed: () async {
            await Analytics.clear();
            setState(() {});
          },
          child: Text(tr('비우기')),
        ),
      ]),
      Text(keepWords(tr('할 일 이름·일기 같은 글은 담지 않아요. 분류·시간·개수만 남아요.')), style: t.bodySmall),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final e in counts) Chip(label: Text('${e.key} ${e.value}', style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
      ]),
      const SizedBox(height: 6),
      for (final e in last)
        Text('${hm(e.at)}  $e', style: const TextStyle(fontSize: 11, fontFamily: 'monospace'), maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 10),
      Text(tr('오류 {p0}개', {'p0': Analytics.errors.length}), style: t.titleSmall),
      for (final e in Analytics.errors.reversed.take(10))
        Text(e, style: const TextStyle(fontSize: 11, color: Color(0xFFB03A2E)), maxLines: 3, overflow: TextOverflow.ellipsis),
    ]);
  }
}
