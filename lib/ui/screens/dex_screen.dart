import '../../l10n/tr.dart';
import '../keep_words.dart';
import '../widgets/fit_text.dart';
import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/species.dart';
import '../sfx.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';
import 'hall_screen.dart' show petRecordsFor;

const _silhouette = Color(0xFF5A4C40);

/// 실루엣: 모양만 보이고 색은 감춘다.
Widget petSilhouette(String asset, double size) => ColorFiltered(
      colorFilter: const ColorFilter.mode(_silhouette, BlendMode.srcIn),
      child: PixelImage(asset, size: size),
    );

/// 캐릭터 도감. 키워 본 종은 도달한 가장 높은 단계 모습으로, 아직 없는 종은 실루엣으로.
class DexScreen extends StatelessWidget {
  const DexScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final shown = [Species.sprout, ...Species.values.where((x) => x != Species.sprout && (x.inShop || c.dexStage(x) != null))];
        final found = shown.where((s) => c.dexStage(s) != null).length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(children: [
              Expanded(child: FitText(tr('캐릭터 도감'), alignment: Alignment.centerLeft, style: Theme.of(context).textTheme.titleLarge)),
              const SizedBox(width: 8),
              Text('$found / ${shown.length}', key: const Key('dexCount'),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF6F6152))),
            ]),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              // 글자를 키우면 그림이 작아지지 않게 칸도 길어진다.
              childAspectRatio: 1 / (1 / 0.82 + 0.34 * (MediaQuery.textScalerOf(context).scale(10) / 10 - 1)),
              children: [for (final s in shown) _card(context, s)],
            ),
          ],
        );
      },
    );
  }

  Widget _card(BuildContext context, Species s) {
    final st = controller.dexStage(s);
    final known = st != null;
    final isNow = controller.state.species == s;
    // 장기 알을 끝까지 키우면 금테.
    final gold = s.isLong && st != null && st >= s.lastStage;
    return GestureDetector(
      key: Key('dex-${s.name}'),
      onTap: () {
        SfxPlayer.play(Sfx.tap);
        showDexDetail(context, controller, s);
      },
      child: Container(
        decoration: BoxDecoration(
          color: known ? const Color(0xFFFFFBF2) : const Color(0xFFEFE8DC),
          border: Border.all(
              color: gold ? const Color(0xFFE0A800) : isNow ? inkColor : const Color(0xFFEADFCB),
              width: gold ? 3 : isNow ? 2 : 1),
          borderRadius: BorderRadius.circular(14),
          boxShadow: gold ? const [BoxShadow(color: Color(0x66FFD24A), blurRadius: 8, spreadRadius: 1)] : null,
        ),
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          Expanded(
            child: Center(
              child: known
                  ? PixelImage(petStageAsset(s, st), size: 80)
                  : petSilhouette(petStageAsset(s, s.lastStage), 80),
            ),
          ),
          FitText(known ? '${gold ? '★ ' : ''}${s.label}' : '???', style: const TextStyle(fontWeight: FontWeight.bold)),
          FitText(
            known ? (isNow ? tr('함께 · {p0}', {'p0': s.names[st]}) : s.names[st]) : tr('키우기 {p0}', {'p0': s.difficultyLabel}),
            style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152)),
          ),
        ]),
      ),
    );
  }
}

/// 도감에서 큰 그림을 누를 때마다 보여 주는 동작.
const _dexAnims = ['cheer', 'hobby', 'eat', 'rest', 'walk_south'];

/// 종 하나의 다섯 단계. 아직 못 본 단계는 실루엣.
Future<void> showDexDetail(BuildContext context, AppController c, Species s) {
  final st = c.dexStage(s);
  // 크게 보는 단계와 동작 차례. 아래 단계 그림을 누르면 그 단계가, 큰 그림을 누르면 다른 동작이 나온다.
  final look = ValueNotifier((st ?? 0, 0));
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(st == null ? '???' : s.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(keepWords(tr('키우기 {p0} · 다 자랄 때까지 {p1}', {'p0': s.difficultyLabel, 'p1': c.growTimeLabel(s)})),
              style: const TextStyle(fontSize: 12, color: Color(0xFF6F6152))),
          const SizedBox(height: 14),
          if (st != null) ...[
            ValueListenableBuilder(
              valueListenable: look,
              builder: (_, v, _) => GestureDetector(
                key: const Key('dexLook'),
                onTap: () => look.value = (v.$1, v.$2 + 1),
                child: PetMotion(key: ValueKey(v), species: s, stage: v.$1, size: 130, anim: _dexAnims[v.$2 % _dexAnims.length]),
              ),
            ),
            const SizedBox(height: 14),
          ],
          // 9단계 친구는 다섯 칸씩 두 줄로 나눠 그림과 이름이 작아지지 않게 한다.
          for (var r = 0; r <= s.lastStage; r += 5)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = r; i < r + 5; i++)
                  Expanded(
                    child: i > s.lastStage
                        ? const SizedBox()
                        : Column(key: Key('dexStage-${s.name}-$i'), children: [
                            st != null && i <= st
                                ? GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      SfxPlayer.play(Sfx.poke);
                                      look.value = (i, 0);
                                    },
                                    child: PixelImage(petStageAsset(s, i), size: 60),
                                  )
                                : petSilhouette(petStageAsset(s, i), 60),
                            const SizedBox(height: 4),
                            Text(st != null && i <= st ? keepWords(s.names[i]) : '?',
                                textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                          ]),
                  ),
              ]),
            ),
          const SizedBox(height: 4),
          petRecordsFor(c, s),
        ]),
      ),
    ),
  );
}
