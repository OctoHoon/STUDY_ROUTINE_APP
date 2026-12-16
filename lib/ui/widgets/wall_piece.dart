import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../../domain/wall.dart';
import 'sky.dart';

final _masks = <String, Future<ui.Image>>{};

Future<ui.Image> _loadMask(String asset) => _masks.putIfAbsent(asset, () async {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    });

/// 벽에 건 장식 하나. 창문이면 유리 자리에 지금 시간대 하늘을 그려 넣는다.
class WallPiece extends StatefulWidget {
  const WallPiece({super.key, required this.item, required this.flip, this.clock});
  final WallItem item;
  final bool flip;
  final DateTime Function()? clock;

  @override
  State<WallPiece> createState() => _WallPieceState();
}

class _WallPieceState extends State<WallPiece> {
  ui.Image? _mask;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WallPiece old) {
    super.didUpdateWidget(old);
    if (old.item.id != widget.item.id) _load();
  }

  void _load() {
    _mask = null;
    if (!widget.item.window) return;
    final id = widget.item.id;
    _loadMask(widget.item.glassAsset).then((m) {
      if (mounted && widget.item.id == id) setState(() => _mask = m);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(widget.item.isoAsset, fit: BoxFit.fill, filterQuality: FilterQuality.none);
    return Transform.flip(
      flipX: widget.flip,
      child: Stack(fit: StackFit.expand, children: [
        if (_mask != null) CustomPaint(painter: _GlassSky(_mask!, widget.clock)),
        img,
      ]),
    );
  }
}

class _GlassSky extends CustomPainter {
  _GlassSky(this.mask, this.clock);
  final ui.Image mask;
  final DateTime Function()? clock;

  @override
  void paint(Canvas canvas, Size size) {
    final h = clock == null ? 12.0 : hourOf(clock!());
    final s = SkyState.at(h);
    final dst = Offset.zero & size;
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
      mask,
      Rect.fromLTWH(0, 0, mask.width.toDouble(), mask.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.none,
    );
    final sky = Paint()
      ..blendMode = BlendMode.srcIn
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [s.top, Color.lerp(s.top, s.bottom, 0.8)!],
      ).createShader(dst);
    canvas.drawRect(dst, sky);
    if (s.night > 0.1) {
      final px = size.width / 64;
      final r = math.Random(7);
      final star = Paint()
        ..blendMode = BlendMode.srcATop
        ..color = Color.fromRGBO(255, 248, 220, s.night);
      for (var i = 0; i < 7; i++) {
        canvas.drawRect(
            Rect.fromLTWH((8 + r.nextInt(44)) * px, (6 + r.nextInt(48)) * px, px, px), star);
      }
    } else if (s.day > 0.5) {
      // 낮엔 유리에 흰 구름 한 조각
      final px = size.width / 64;
      final cloud = Paint()
        ..blendMode = BlendMode.srcATop
        ..color = Colors.white.withValues(alpha: 0.85 * s.day);
      canvas.drawRect(Rect.fromLTWH(14 * px, 22 * px, 12 * px, 3 * px), cloud);
      canvas.drawRect(Rect.fromLTWH(17 * px, 20 * px, 6 * px, 2 * px), cloud);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassSky old) => old.mask != mask;
}
