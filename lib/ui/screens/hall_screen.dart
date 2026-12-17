import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/hall.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';
import 'dex_screen.dart';

const _sub = Color(0xFF8A7A6A);
const _gold = Color(0xFFE0A800);
const _red = Color(0xFFD94A3A);

/// 도감 탭: 위에서 [도감 | 명예의 전당]을 고른다.
class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    Widget seg(int i, String label, IconData icon) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          key: Key('album-$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            SfxPlayer.play(Sfx.tap);
            setState(() => _tab = i);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFD24A) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: on ? Border.all(color: inkColor, width: 2) : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 16, color: on ? inkColor : _sub),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 14, color: on ? inkColor : _sub)),
            ]),
          ),
        ),
      );
    }

    return Column(children: [
      Container(
        color: const Color(0xFFFFF6DA),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: Row(children: [
          seg(0, '도감', Icons.auto_stories_outlined),
          const SizedBox(width: 8),
          seg(1, '명예의 전당', Icons.emoji_events_outlined),
        ]),
      ),
      Expanded(child: _tab == 0 ? DexScreen(controller: widget.controller) : HallScreen(controller: widget.controller)),
    ]);
  }
}

String _hours(int minutes) {
  if (minutes < 60) return '$minutes분';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h시간' : '$h시간 $m분';
}

String _dots(Species s, int stage) => '${'●' * (stage + 1)}${'○' * (s.lastStage - stage).clamp(0, 20)}';

/// 명예의 전당: 지금 가훈과 이룬 가훈들.
class HallScreen extends StatelessWidget {
  const HallScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final st = c.state;
        final done = c.doneGoals.reversed.toList();
        final since = st.goalSince ?? st.petSince ?? c.todayKey;
        final dPlus = DateTime.parse(c.todayKey).difference(DateTime.parse(since)).inDays + 1;
        return ListView(
          key: const Key('hallList'),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Row(children: [
              Text('명예의 전당', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              Text('이룬 가훈 ${done.length}', style: const TextStyle(fontWeight: FontWeight.bold, color: _sub)),
            ]),
            const SizedBox(height: 4),
            const Text('이룬 가훈과 그때 함께한 친구가 여기 남아요.', style: TextStyle(fontSize: 12, color: _sub)),
            const SizedBox(height: 12),
            if ((st.goal ?? '').isNotEmpty)
              Container(
                key: const Key('hallNow'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: inkColor, width: 2),
                ),
                child: Row(children: [
                  if (st.species != null) PixelImage(petStageAsset(st.species!, c.stage), size: 56),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('지금 걸린 가훈 · D+$dPlus', style: const TextStyle(fontSize: 12, color: _sub)),
                      const SizedBox(height: 2),
                      Text(st.goal!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: inkColor)),
                      const SizedBox(height: 4),
                      Text(
                        '${dotDate(since)}부터 · 함께하는 친구 ${st.petName ?? ''} · 기록 ${_hours(c.minutesBetween(since, c.todayKey))}',
                        style: const TextStyle(fontSize: 12, color: _sub),
                      ),
                    ]),
                  ),
                ]),
              ),
            const SizedBox(height: 14),
            if (done.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  '아직 이룬 가훈이 없어요.\n목표를 이루면 거실 가훈 액자를 눌러 \'이뤘어요!\'를 골라 주세요.\n여기에 금색 카드로 남아요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.5, color: _sub),
                ),
              ),
            for (final g in done) ...[_DoneCard(controller: c, goal: g), const SizedBox(height: 12)],
          ],
        );
      },
    );
  }
}

class _DoneCard extends StatelessWidget {
  const _DoneCard({required this.controller, required this.goal});
  final AppController controller;
  final DoneGoal goal;

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final hung = controller.doneHung(g.index);
    final stats = [
      if (g.minutes != null) '기록 ${_hours(g.minutes!)}',
      if (g.days != null && g.days! > 0) '출석 ${g.days}일',
      if (g.top != null) '많이 한 활동 ${g.top}',
    ].join(' · ');
    return Container(
      key: Key('doneCard-${g.index}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x44FFD24A), blurRadius: 8, spreadRadius: 1)],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(right: 56),
            child: Text(g.goal, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: inkColor)),
          ),
          const SizedBox(height: 4),
          Text(
            g.since == null ? '${dotDate(g.day)} 이룸' : '${dotDate(g.since!)} ~ ${dotDate(g.day)} · ${g.span}일',
            style: const TextStyle(fontSize: 12, color: _sub),
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(stats, style: const TextStyle(fontSize: 12, color: _sub)),
          ],
          if (g.pets.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('함께한 친구', style: TextStyle(fontSize: 12, color: _sub)),
            const SizedBox(height: 2),
            Wrap(spacing: 10, runSpacing: 4, children: [
              for (final p in g.pets)
                Column(mainAxisSize: MainAxisSize.min, children: [
                  PixelImage(petStageAsset(p.species, p.stage.clamp(0, p.species.lastStage)), size: 48),
                  Text(p.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  Text(_dots(p.species, p.stage.clamp(0, p.species.lastStage)),
                      style: const TextStyle(fontSize: 9, color: _sub)),
                ]),
            ]),
          ],
          if ((g.note ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('“${g.note}”', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: inkColor)),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: Key('doneWall-${g.index}'),
              onPressed: () async {
                SfxPlayer.play(Sfx.tap);
                final ok = await controller.toggleDoneOnWall(g.index);
                if (!context.mounted) return;
                final msg = !ok
                    ? '빈 벽이 없어요. 상점에서 벽 장식을 하나 떼어 주세요.'
                    : controller.doneHung(g.index) && controller.lastDoneCovered
                        ? '벽에 걸었어요. 앞의 가구에 조금 가려지면 상점에서 가구를 옮겨 주세요.'
                        : null;
                if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
              },
              icon: Icon(hung ? Icons.check : Icons.photo_outlined, size: 16),
              label: Text(hung ? '집 벽에 걸려 있어요 (내리기)' : '집 벽에 걸기'),
            ),
          ),
        ]),
        Positioned(
          right: -2,
          top: -2,
          child: Transform.rotate(
            angle: -0.25,
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x18D94A3A),
                border: Border.all(color: _red, width: 3),
              ),
              child: const Text('이룸', style: TextStyle(fontSize: 15, color: _red, fontWeight: FontWeight.w900)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// 도감 상세 아래: 이 종으로 키운 펫들.
Widget petRecordsFor(AppController c, Species s) {
  final rows = [for (final e in c.state.petLog) if (e['sp'] == s.name) e];
  if (rows.isEmpty) return const SizedBox.shrink();
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SizedBox(height: 14),
    const Text('함께한 친구', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
    const SizedBox(height: 4),
    for (final e in rows.reversed)
      Builder(builder: (context) {
        final open = e['to'] == null && c.state.species == s;
        final stage = (open ? c.stage : (int.tryParse(e['stage'] ?? '') ?? 0)).clamp(0, s.lastStage);
        final grad = stage >= s.lastStage;
        return Padding(
          key: Key('petRecord-${s.name}-${e['from']}'),
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            PixelImage(petStageAsset(s, stage), size: 36),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['name'] ?? s.label}  ${_dots(s, stage)}${grad ? '  🎓 졸업' : ''}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                Text(
                  '${dotDate(e['from'] ?? '')} ~ ${e['to'] == null ? '지금' : dotDate(e['to']!)} · 기록 ${_hours(c.petEntryMinutes(e))}',
                  style: const TextStyle(fontSize: 12, color: _sub),
                ),
              ]),
            ),
          ]),
        );
      }),
  ]);
}
