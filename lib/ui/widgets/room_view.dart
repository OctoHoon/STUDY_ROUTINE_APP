import 'package:flutter/material.dart';

/// 임시 아이소메트릭 방. 가구 배치는 4단계에서 Flame으로 옮긴다.
class RoomPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final top = Offset(w / 2, h * 0.38);
    final left = Offset(0, h * 0.62);
    final right = Offset(w, h * 0.62);
    final bottom = Offset(w / 2, h * 0.92);
    final wallH = h * 0.36;

    // 왼쪽 벽
    final lw = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(top.dx, top.dy)
      ..lineTo(top.dx, top.dy - wallH)
      ..lineTo(left.dx, left.dy - wallH)
      ..close();
    canvas.drawPath(lw, Paint()..color = const Color(0xFFFFF1D6));
    // 오른쪽 벽
    final rw = Path()
      ..moveTo(right.dx, right.dy)
      ..lineTo(top.dx, top.dy)
      ..lineTo(top.dx, top.dy - wallH)
      ..lineTo(right.dx, right.dy - wallH)
      ..close();
    canvas.drawPath(rw, Paint()..color = const Color(0xFFFCE4C4));
    // 벽지 줄무늬
    final stripe = Paint()
      ..color = const Color(0xFFF6D7A7).withValues(alpha: 0.6)
      ..strokeWidth = 2;
    for (var i = 1; i < 8; i++) {
      final f = i / 8;
      final a = Offset.lerp(left, top, f)!;
      canvas.drawLine(a, a.translate(0, -wallH), stripe);
      final b = Offset.lerp(right, top, f)!;
      canvas.drawLine(b, b.translate(0, -wallH), stripe);
    }
    // 바닥
    final floor = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(floor, Paint()..color = const Color(0xFFE8C9A0));
    // 바닥 격자 8x8
    final grid = Paint()
      ..color = const Color(0xFFD9B587)
      ..strokeWidth = 1;
    for (var i = 1; i < 8; i++) {
      final f = i / 8;
      canvas.drawLine(Offset.lerp(top, left, f)!, Offset.lerp(right, bottom, f)!, grid);
      canvas.drawLine(Offset.lerp(top, right, f)!, Offset.lerp(left, bottom, f)!, grid);
    }
    // 러그
    final c = Offset(w / 2, h * 0.70);
    final rug = Path()
      ..moveTo(c.dx, c.dy - h * 0.09)
      ..lineTo(c.dx + w * 0.22, c.dy)
      ..lineTo(c.dx, c.dy + h * 0.09)
      ..lineTo(c.dx - w * 0.22, c.dy)
      ..close();
    canvas.drawPath(rug, Paint()..color = const Color(0xFFF4A6B7));
    // 책상(오른쪽 벽 앞)
    final d = Offset(w * 0.75, h * 0.55);
    final deskTop = Path()
      ..moveTo(d.dx, d.dy - h * 0.04)
      ..lineTo(d.dx + w * 0.1, d.dy)
      ..lineTo(d.dx, d.dy + h * 0.04)
      ..lineTo(d.dx - w * 0.1, d.dy)
      ..close();
    final leg = Paint()
      ..color = const Color(0xFF9C6B44)
      ..strokeWidth = 3;
    canvas.drawLine(Offset(d.dx - w * 0.09, d.dy), Offset(d.dx - w * 0.09, d.dy + h * 0.07), leg);
    canvas.drawLine(Offset(d.dx, d.dy + h * 0.04), Offset(d.dx, d.dy + h * 0.11), leg);
    canvas.drawLine(Offset(d.dx + w * 0.09, d.dy), Offset(d.dx + w * 0.09, d.dy + h * 0.07), leg);
    canvas.drawPath(deskTop, Paint()..color = const Color(0xFFB98356));
    // 창문(오른쪽 벽)
    final win = Offset.lerp(right, top, 0.55)!;
    final wp = Path()
      ..moveTo(win.dx - w * 0.08, win.dy - wallH * 0.75 + h * 0.035)
      ..lineTo(win.dx + w * 0.08, win.dy - wallH * 0.75 - h * 0.035)
      ..lineTo(win.dx + w * 0.08, win.dy - wallH * 0.35 - h * 0.035)
      ..lineTo(win.dx - w * 0.08, win.dy - wallH * 0.35 + h * 0.035)
      ..close();
    canvas.drawPath(wp, Paint()..color = const Color(0xFFBFE6FF));
    canvas.drawPath(
        wp,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 왼쪽 벽에 걸린 가훈 액자.
class MottoFrame extends StatelessWidget {
  const MottoFrame({super.key, required this.text, this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Transform(
        transform: Matrix4.skewY(-0.45),
        alignment: Alignment.center,
        child: Container(
          width: 120,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF8B5A3C),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26, offset: Offset(1, 2))],
          ),
          child: Container(
            color: const Color(0xFFFFFBF0),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF5A4A42)),
            ),
          ),
        ),
      ),
    );
  }
}
