import 'package:flutter/material.dart';

import '../../data/app_controller.dart';
import '../../domain/models.dart';
import '../../l10n/tr.dart';
import '../keep_words.dart';
import '../sfx.dart';

/// 체크만 하는 할 일을 체크하거나 푼다. 이걸로 오늘 할 일을 모두 했으면 알려 준다.
Future<void> toggleTaskCheck(BuildContext context, AppController c, TaskItem t) async {
  final had = c.perfectReadyToday != null, could = c.canStampToday;
  final on = await c.toggleCheck(t.id);
  SfxPlayer.play(on ? Sfx.goal : Sfx.tap);
  if (!context.mounted) return;
  // 바로 풀면 방금 띄운 '모두 달성!'이 거짓말로 남지 않게 거둔다.
  if (!on) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  if (!on) return;
  final line = switch (c.perfectReadyToday) {
    (final s, _) when !had => tr('모두 달성! 하루 마감 때 씨앗 {p0} 더 받아요', {'p0': s}),
    _ when !could && c.canStampToday => tr('오늘 할 일을 모두 체크했어요. 하루 마감에서 도장을 찍어요!'),
    _ => null,
  };
  if (line == null) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      persist: false,
      content: Text(keepWords(line)),
      // 알림이 할 일 칸을 덮으니, 잘못 눌렀을 때 바로 풀 수 있게 한다.
      action: SnackBarAction(
        label: tr('undo::되돌리기'),
        textColor: const Color(0xFFFFD24A),
        onPressed: () {
          if (c.checkedToday(t.id)) c.toggleCheck(t.id);
        },
      ),
    ));
}

/// 체크 칸 그림: 안 했으면 빈 동그라미, 했으면 분류 색에 체크.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.done, required this.color, this.size = 32});
  final bool done;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: done ? color : Colors.white,
          borderRadius: BorderRadius.circular(size * 0.3),
          border: Border.all(color: const Color(0xFF2B2233), width: 2),
        ),
        child: done ? Icon(Icons.check_rounded, size: size * 0.72, color: const Color(0xFF2B2233)) : null,
      );
}
