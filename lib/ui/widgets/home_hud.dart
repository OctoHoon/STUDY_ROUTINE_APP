import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/tr.dart';
import 'currency.dart';

/// 집 화면 오른쪽 위에 줄로 매달린 나무 팻말: 날짜·요일·시간, 그 아래 씨앗(새싹 그림) 수.
/// 뒤의 벽 장식·집을 만질 수 있게 손가락은 그대로 통과시킨다.
class HomeHud extends StatefulWidget {
  const HomeHud({super.key, required this.clock, required this.seeds, this.compact = false, this.sideBySide = false});
  final DateTime Function() clock;
  final int seeds;

  /// 키 작은 폰(SE): 아래 시점 단추와 닿지 않게 줄과 여백을 줄인다.
  final bool compact;

  /// 아주 작은 폰(키 600 미만): 집이 낮아 두 팻말을 옆으로 나란히 건다.
  final bool sideBySide;

  /// 집 화면이 말풍선·안내 글을 비켜 띄울 자리(팻말 폭·높이에 여유를 더한 값).
  static const reserved = Size(116, 92);

  @override
  State<HomeHud> createState() => _HomeHudState();
}

class _HomeHudState extends State<HomeHud> with WidgetsBindingObserver {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arm();
  }

  /// 분이 바뀌는 순간에만 다시 그린다(초마다 그리면 배터리만 쓴다).
  void _arm() {
    _t?.cancel();
    final now = widget.clock();
    _t = Timer(Duration(milliseconds: 60020 - now.second * 1000 - now.millisecond), _refresh);
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _arm();
  }

  // 앱을 다시 열면 멈춰 있던 시간을 바로 맞춘다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    super.dispose();
  }

  static const _ink = TextStyle(color: inkColor, height: 1.15);

  static BoxDecoration _wood(Color c) => BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: inkColor, width: 2),
        boxShadow: const [BoxShadow(offset: Offset(0, 2), color: inkColor)],
      );

  static Widget _ropes(double gap, double h) => SizedBox(
        width: gap,
        height: h,
        child: const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_Rope(), _Rope()]),
      );

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final loc = appLang.name;
    final small = widget.compact;
    final date = Container(
      decoration: _wood(const Color(0xFFE9B872)),
      padding: small ? const EdgeInsets.fromLTRB(9, 1, 9, 2) : const EdgeInsets.fromLTRB(11, 4, 11, 5),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${DateFormat.MMMd(loc).format(now)} ${DateFormat.E(loc).format(now)}', key: const Key('hudDate'), style: _ink.copyWith(fontSize: small ? 12 : 12.5)),
        Text(DateFormat.jm(loc).format(now), key: const Key('hudTime'), style: _ink.copyWith(fontSize: small ? 15 : 16, fontWeight: FontWeight.bold)),
      ]),
    );
    final seeds = Semantics(
      label: tr('씨앗'),
      child: Container(
        decoration: _wood(const Color(0xFFF6DDAE)),
        padding: small ? const EdgeInsets.fromLTRB(7, 0, 8, 1) : const EdgeInsets.fromLTRB(8, 2, 9, 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          // 10칸 도트 그림이라 정확히 두 배(20)로.
          Image.asset(seedIcon, width: 20, height: 20, filterQuality: FilterQuality.none),
          const SizedBox(width: 4),
          Text(commas(widget.seeds), key: const Key('hudSeeds'), style: _ink.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
    return IgnorePointer(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: small ? 1.0 : 1.2,
        child: widget.sideBySide
            ? Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Column(mainAxisSize: MainAxisSize.min, children: [_ropes(40, 3), seeds]),
                const SizedBox(width: 6),
                Column(mainAxisSize: MainAxisSize.min, children: [_ropes(64, 3), date]),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                _ropes(64, small ? 3 : 9),
                date,
                _ropes(40, small ? 4 : 6),
                seeds,
              ]),
      ),
    );
  }
}

class _Rope extends StatelessWidget {
  const _Rope();
  @override
  Widget build(BuildContext context) => Container(width: 3, color: const Color(0xFFC79A63));
}
