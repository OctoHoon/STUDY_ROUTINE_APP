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
      Text('시험용', style: t.headlineSmall),
      Text('이 탭은 주소 뒤에 ?test=1 을 붙여 연 기기에서만 보여요.', style: t.bodySmall),
      const SizedBox(height: 8),
      // 앱이 아는 시각 바꾸기(잠·음악·하늘·말풍선이 모두 따라감). 앱을 다시 열면 실제 시각으로 돌아간다.
      Text('앱 시각 (시험용)', style: t.titleSmall),
      const SizedBox(height: 4),
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => SegmentedButton<int>(
          key: const Key('skyHourPick'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: -1, label: Text('실제')),
            ButtonSegment(value: 9, label: Text('아침')),
            ButtonSegment(value: 13, label: Text('낮')),
            ButtonSegment(value: 18, label: Text('노을')),
            ButtonSegment(value: 21, label: Text('밤')),
            ButtonSegment(value: 1, label: Text('잘 때')),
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
            showEvolveScene(context, species: sp, from: from, to: from + 1, name: st.petName ?? sp.label);
          },
          child: const Text('진화 장면 보기'),
        ),
        OutlinedButton(
          key: const Key('previewHatch'),
          onPressed: () {
                        showEvolveScene(context, species: sp, from: 0, to: 1, name: st.petName ?? sp.label);
          },
          child: const Text('알 깨는 장면 보기'),
        ),
        OutlinedButton(
          key: const Key('previewEggArrival'),
          onPressed: () => showEggArrival(context, species: Species.frog, leaving: st.petName),
          child: const Text('알 도착 보기'),
        ),
        OutlinedButton(
          key: const Key('previewFortune'),
          onPressed: () => showFortuneFruit(context, fortunes[DateTime.now().second % fortunes.length]),
          child: const Text('열매 글귀 보기'),
        ),
        OutlinedButton(
          key: const Key('previewGraduation'),
          onPressed: () => showGraduation(context, species: sp, stage: sp.lastStage, name: st.petName ?? sp.label),
          child: const Text('졸업식 보기'),
        ),
        OutlinedButton(
          key: const Key('previewGoal'),
          onPressed: () => showGoalAchieved(context, st.goal ?? '매일 한 걸음'),
          child: const Text('목표 이룸 보기'),
        ),
        OutlinedButton(
          key: const Key('previewEvent'),
          onPressed: () => showEventGift(
              context,
              eventOn(DateTime(2027, 1, 1), birthday: '01-01', petName: st.petName ?? sp.label)!,
              300,
              petStageAsset(sp, c.stage)),
          child: const Text('생일 축하 보기'),
        ),
        OutlinedButton(
          key: const Key('previewEntrance'),
          onPressed: c.debugReplayEntrance,
          child: const Text('입장 장면 다시(집 탭)'),
        ),
      ]),
      const SizedBox(height: 4),
      Text('출석: 아래를 누른 뒤 집 화면의 "하루 마감"으로 도장을 찍어 보세요.', style: t.bodySmall),
      Wrap(spacing: 8, children: [
        for (final n in [0, 2, 6, 13])
          OutlinedButton(
            key: Key('streak-$n'),
            onPressed: () async {
              await c.debugSetStreak(n);
              done(n == 0 ? '출석 기록을 비웠어요' : '어제까지 $n일 연속으로 만들었어요. 오늘 찍으면 ${n + 1}일째');
            },
            child: Text(n == 0 ? '출석 비우기' : '어제까지 $n일 연속'),
          ),
      ]),
      const SizedBox(height: 16),
      Text('캐릭터', style: t.titleMedium),
      const SizedBox(height: 8),
      for (final s in Species.values) ...[
        Text('${s.label} (${s.difficulty})', style: t.bodyMedium),
        const SizedBox(height: 4),
        SizedBox(
          height: 92,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i <= s.lastStage; i++)
              GestureDetector(
                key: Key('pick-${s.name}-$i'),
                onTap: () async {
                  await c.debugSetPet(s, i);
                  done('${s.label} ${s.names[i]}(으)로 바꿨어요');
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
        const Text('진화 갈래: '),
        DropdownButton<TaskCategory?>(
          value: st.branch,
          items: [
            const DropdownMenuItem(value: null, child: Text('아직 없음')),
            for (final b in TaskCategory.values) DropdownMenuItem(value: b, child: Text(b.branchLabel)),
          ],
          onChanged: (b) => c.debugSetBranch(b),
        ),
      ]),
      Text('햇살 ${st.sunshine}', style: t.bodySmall),
      const Divider(height: 32),
      Text('상점', style: t.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton(
          key: const Key('addSeeds'),
          onPressed: () async {
            await c.debugAddSeeds(10000);
            done('씨앗 10,000개를 넣었어요');
          },
          child: const Text('씨앗 +10,000'),
        ),
        FilledButton(
          key: const Key('ownAll'),
          onPressed: () async {
            await c.debugOwnAll();
            done('가구를 모두 가졌어요. 꾸미기에서 놓아 보세요');
          },
          child: const Text('가구 모두 갖기'),
        ),
        OutlinedButton(
          onPressed: () async {
            await c.debugResetRoom();
            done('방을 처음 상태로 되돌렸어요');
          },
          child: const Text('방 처음으로'),
        ),
      ]),
      Text('씨앗 ${st.seeds}개', style: t.bodySmall),
      const Divider(height: 32),
      OutlinedButton(
        onPressed: () => c.setTestMode(false),
        child: const Text('시험용 탭 끄기'),
      ),
    ]);
  }
}
