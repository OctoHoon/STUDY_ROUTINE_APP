import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/furniture.dart';
import '../widgets/currency.dart';
import '../widgets/pet_sprite.dart';
import '../widgets/room_stage.dart';

/// 방 꾸미기: 위에는 칸이 보이는 방, 아래에는 상점·내 가구.
/// 가구를 고르고 방의 칸을 누르면 그 칸에 놓인다(이미 놓인 가구면 옮겨진다).
class DecorateScreen extends StatefulWidget {
  const DecorateScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DecorateScreen> createState() => _DecorateScreenState();
}

class _DecorateScreenState extends State<DecorateScreen> {
  ShopTab _tab = ShopTab.study;
  String? _selected;
  PlacementPreview? _preview;

  AppController get c => widget.controller;

  void _snack(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 1600)));
  }

  Future<void> _tapCell(int col, int row) async {
    final id = _selected;
    if (id == null) {
      // 고른 가구가 없으면 누른 칸의 가구를 고른다.
      for (final p in c.state.placements.reversed) {
        if (p.cells.contains((col, row)) && !p.item.flat) {
          setState(() => _selected = p.itemId);
          return;
        }
      }
      for (final p in c.state.placements) {
        if (p.cells.contains((col, row))) {
          setState(() => _selected = p.itemId);
          return;
        }
      }
      return;
    }
    final item = furnitureById(id)!;
    final cur = c.placementOf(id);
    final flipped = cur?.flipped ?? false;
    final w = flipped ? item.h : item.w, h = flipped ? item.w : item.h;
    // 누른 칸이 가구의 가운데쯤 오도록 맞춘다.
    final pc = (col - (w - 1) ~/ 2).clamp(0, roomCols - w);
    final pr = (row - (h - 1) ~/ 2).clamp(0, roomRows - h);
    final ok = await c.place(id, pc, pr);
    if (!ok) {
      final p = Placement(itemId: id, c: pc, r: pr, flipped: flipped);
      setState(() => _preview = PlacementPreview(p, false));
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _preview = null);
      });
      _snack('다른 가구와 겹쳐요.');
    } else {
      setState(() => _preview = null);
    }
  }

  Future<void> _buy(FurnitureItem f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(f.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          PixelImage(f.asset, size: 120),
          const SizedBox(height: 8),
          Text('씨앗 ${f.price}개로 살까요?\n지금 가진 씨앗 ${c.state.seeds}개'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('그만두기')),
          FilledButton(
            key: const Key('confirmBuy'),
            onPressed: c.state.seeds >= f.price ? () => Navigator.pop(ctx, true) : null,
            child: const Text('사기'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (await c.buy(f.id)) {
      setState(() => _selected = f.id);
      _snack('${f.name}을(를) 샀어요! 방의 칸을 눌러 놓아 보세요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final st = c.state;
        final sel = _selected == null ? null : furnitureById(_selected!);
        final selPlaced = sel == null ? null : c.placementOf(sel.id);
        return Scaffold(
          appBar: AppBar(
            title: const Text('방 꾸미기'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CurrencyChip(icon: seedIcon, value: st.seeds, label: '씨앗'),
              ),
            ],
          ),
          body: Column(children: [
            RoomStage(
              species: st.species!,
              stage: c.stage,
              placements: st.placements,
              showPet: false,
              showGrid: true,
              selected: _selected,
              preview: _preview,
              onCellTap: _tapCell,
            ),
            Container(height: 2, color: inkColor),
            SizedBox(
              height: 52,
              child: sel == null
                  ? const Center(
                      child: Text('가구를 고른 뒤 방의 칸을 눌러 놓아요',
                          style: TextStyle(fontSize: 13, color: Color(0xFF8A7A6A))))
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(children: [
                        Expanded(
                          child: Text(selPlaced == null ? '${sel.name}: 놓을 칸을 누르세요' : sel.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        if (selPlaced != null) ...[
                          TextButton.icon(
                            key: const Key('rotateButton'),
                            onPressed: () async {
                              if (!await c.rotate(sel.id)) _snack('돌릴 자리가 없어요.');
                            },
                            icon: const Icon(Icons.rotate_90_degrees_ccw, size: 18),
                            label: const Text('돌리기'),
                          ),
                          TextButton.icon(
                            key: const Key('putAwayButton'),
                            onPressed: () async {
                              await c.putAway(sel.id);
                              setState(() => _selected = null);
                            },
                            icon: const Icon(Icons.inventory_2_outlined, size: 18),
                            label: const Text('넣기'),
                          ),
                        ],
                        IconButton(
                          onPressed: () => setState(() => _selected = null),
                          icon: const Icon(Icons.close),
                        ),
                      ]),
                    ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final t in ShopTab.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Text(t.label),
                        selected: _tab == t,
                        onSelected: (_) => setState(() => _tab = t),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                padding: const EdgeInsets.all(10),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.78,
                children: [
                  for (final f in furnitureCatalog.where((f) => f.tab == _tab)) _card(f),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _card(FurnitureItem f) {
    final owned = c.owns(f.id);
    final placed = c.placementOf(f.id) != null;
    final selected = _selected == f.id;
    return GestureDetector(
      key: Key('item-${f.id}'),
      onTap: () => owned ? setState(() => _selected = selected ? null : f.id) : _buy(f),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1B8) : const Color(0xFFFFFBF2),
          border: Border.all(color: selected ? inkColor : const Color(0xFFEADFCB), width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          Expanded(child: Center(child: PixelImage(f.asset, size: 76))),
          Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 2),
          if (owned)
            Text(placed ? '방에 있음' : '가지고 있음',
                style: TextStyle(fontSize: 11, color: placed ? const Color(0xFF3E8E4A) : Colors.black54))
          else
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset(seedIcon, width: 14, height: 14, filterQuality: FilterQuality.none),
              const SizedBox(width: 3),
              Text('${f.price}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ]),
        ]),
      ),
    );
  }
}
