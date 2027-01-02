import 'package:flutter/material.dart';

/// 한 줄 글. 칸보다 길면 '…'로 자르지 않고 그만큼만 글자를 줄인다(좁은 칸의 이름·영어 낱말용).
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, this.style, this.alignment = Alignment.center, this.semanticsLabel});
  final String text;
  final TextStyle? style;
  final Alignment alignment;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(text, maxLines: 1, softWrap: false, semanticsLabel: semanticsLabel, style: style),
      );
}
