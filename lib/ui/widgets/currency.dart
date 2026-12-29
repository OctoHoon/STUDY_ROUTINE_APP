import 'package:flutter/material.dart';

/// 씨앗(화폐)과 햇살(경험치) 표시. 아이콘은 도트 그림이다.
class CurrencyChip extends StatelessWidget {
  const CurrencyChip({super.key, required this.icon, required this.value, required this.label, this.prefix = ''});
  final String icon;
  final int value;
  final String label;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(child: Tooltip(
      message: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: inkColor, width: 2),
          boxShadow: const [BoxShadow(offset: Offset(0, 2), color: inkColor)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(icon, width: 18, height: 18, filterQuality: FilterQuality.none, excludeFromSemantics: true),
          const SizedBox(width: 4),
          Text('$prefix${commas(value)}', style: const TextStyle(fontSize: 13, color: inkColor)),
        ]),
      ),
    ));
  }
}

const seedIcon = 'assets/ui/seed.png';
const sunIcon = 'assets/ui/sun.png';
const playIcon = 'assets/ui/play.png';

/// 도트 그림과 맞춘 진한 선 색.
const inkColor = Color(0xFF2B2233);

/// 1234 → '1,234'.
String commas(int v) {
  final s = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
