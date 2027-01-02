import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/storage.dart';
import '../l10n/tr.dart';
import 'keep_words.dart';
import 'theme.dart';
import 'widgets/currency.dart';

/// 저장소를 열지 못했을 때의 화면. 기록은 건드리지 않고 다시 시도만 한다.
class LoadErrorApp extends StatelessWidget {
  const LoadErrorApp({super.key, required this.retry});
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: haruTheme(),
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(keepWords(tr('기록을 여는 데 문제가 생겼어요')),
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(keepWords(tr('기록은 지우지 않았어요. 다시 해 보고, 그래도 안 되면 휴대폰을 껐다 켜 주세요.')),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: retry, child: Text(tr('다시 시도'))),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// 저장 파일이 깨져 있었으면 어떻게 했는지 한 번 알리고, 저장을 못 하고 있으면 위에 띠로 알린다.
class StorageNotice extends StatefulWidget {
  const StorageNotice({super.key, required this.controller, required this.child});
  final AppController controller;
  final Widget child;

  @override
  State<StorageNotice> createState() => _StorageNoticeState();
}

class _StorageNoticeState extends State<StorageNotice> {
  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (c.loadOutcome != LoadOutcome.ok) WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
  }

  Future<void> _tell() async {
    final o = c.loadOutcome;
    if (!mounted || o == LoadOutcome.ok) return;
    c.clearLoadOutcome();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('기록 일부가 깨져 있었어요')),
        content: Text(keepWords(switch (o) {
          LoadOutcome.trimmed => tr('읽을 수 없는 몇 줄만 빼고 모두 불러왔어요.'),
          LoadOutcome.fromCopy => tr('하루 한 번 남기는 자동 사본으로 되돌렸어요. 마지막에 한 기록이 빠졌을 수 있어요.'),
          _ => tr('자동 사본도 읽을 수 없었어요. 백업 파일이 있으면 첫 화면 아래 \'백업 불러오기\'로 되돌릴 수 있어요.'),
        })),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('확인')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) => Column(children: [
          if (c.saveFailed)
            Material(
              key: const Key('saveFailed'),
              color: const Color(0xFFFFE1DC),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(keepWords(tr('기록을 저장하지 못했어요. 휴대폰 저장 공간을 확인해 주세요.')),
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: inkColor)),
                ),
              ),
            ),
          Expanded(
            child: MediaQuery.removePadding(context: context, removeTop: c.saveFailed, child: widget.child),
          ),
        ]),
      );
}
