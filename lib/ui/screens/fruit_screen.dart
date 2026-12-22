import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';

import '../../data/app_controller.dart';
import '../widgets/currency.dart';

const _sub = Color(0xFF8A7A6A);

/// 앨범 '열매 글귀': 하루를 마감할 때 열매에서 나온 글귀를 모아 본다(새것이 위).
class FruitScreen extends StatelessWidget {
  const FruitScreen({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final log = controller.fortuneLog;
        return ListView(
          key: const Key('fruitList'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(children: [
              Expanded(child: Text(tr('열매 글귀'), style: Theme.of(context).textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Text(tr('{p0}개', {'p0': log.length}), style: const TextStyle(fontSize: 14, color: _sub)),
            ]),
            const SizedBox(height: 4),
            Text(keepWords(tr('하루를 마감하면 열매가 열리고, 안에 든 글귀가 여기 모여요.')), style: TextStyle(fontSize: 13, color: _sub)),
            const SizedBox(height: 14),
            if (log.isEmpty)
              Container(
                key: const Key('fruitEmpty'),
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBF2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE6D9BF), width: 2),
                ),
                child: Column(children: [
                  const Text('🍑', style: TextStyle(fontSize: 36)),
                  const SizedBox(height: 8),
                  Text(keepWords(tr('아직 모은 글귀가 없어요.\n오늘 하루를 마감하면 첫 열매가 열려요!')),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.5, color: _sub)),
                ]),
              )
            else
              for (final (d, f) in log)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: inkColor, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 2))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Text('🍑', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 6),
                      Text(d.replaceAll('-', '.'), style: const TextStyle(fontSize: 12, color: _sub)),
                    ]),
                    const SizedBox(height: 6),
                    Text(niceLines(f), style: const TextStyle(fontSize: 15, height: 1.5, color: inkColor)),
                  ]),
                ),
          ],
        );
      },
    );
  }
}
