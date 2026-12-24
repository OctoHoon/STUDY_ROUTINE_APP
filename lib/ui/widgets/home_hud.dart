import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/tr.dart';
import '../theme.dart';
import 'currency.dart';

/// 시안 비교용. 하나로 정해지면 나머지는 지운다.
enum HudStyle { calendar, sign, pill }

/// 집 화면 오른쪽 위: 요일·날짜·시간과 씨앗(새싹 그림) 수.
/// 뒤의 벽 장식·집을 만질 수 있게 손가락은 그대로 통과시킨다.
class HomeHud extends StatefulWidget {
  const HomeHud({super.key, required this.clock, required this.seeds, this.style = HudStyle.calendar});
  final DateTime Function() clock;
  final int seeds;
  final HudStyle style;

  @override
  State<HomeHud> createState() => _HomeHudState();
}

class _HomeHudState extends State<HomeHud> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  /// 분이 바뀌는 순간에만 다시 그린다(초마다 그리면 배터리만 쓴다).
  void _arm() {
    final now = widget.clock();
    _t = Timer(Duration(milliseconds: 60000 - (now.second * 1000 + now.millisecond) + 20), () {
      if (!mounted) return;
      setState(() {});
      _arm();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  static const _ink = TextStyle(color: inkColor, height: 1.15);

  Widget _seeds({double icon = 20, double font = 14}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(seedIcon, width: icon, height: icon, filterQuality: FilterQuality.none),
        const SizedBox(width: 4),
        Text(commas(widget.seeds), style: _ink.copyWith(fontSize: font, fontWeight: FontWeight.bold)),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final loc = appLang.name;
    final ko = appLang == AppLang.ko;
    final time = DateFormat.jm(loc).format(now);
    final wd = DateFormat.E(loc).format(now);
    final wdColor = switch (now.weekday) {
      DateTime.sunday => HaruColors.stamp,
      DateTime.saturday => const Color(0xFF4A7FC4),
      _ => inkColor,
    };
    final child = switch (widget.style) {
      HudStyle.calendar => _calendar(now, loc, ko, time, wd, wdColor),
      HudStyle.sign => _sign(now, loc, ko, time, wd),
      HudStyle.pill => _pill(now, time, wd, wdColor),
    };
    return IgnorePointer(
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child),
    );
  }

  BoxDecoration _card(double r) => BoxDecoration(
        color: HaruColors.paper,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: inkColor, width: 2),
        boxShadow: const [BoxShadow(offset: Offset(0, 2), color: inkColor)],
      );

  // 가: 뜯어 쓰는 달력 + 시간·씨앗.
  Widget _calendar(DateTime now, String loc, bool ko, String time, String wd, Color wdColor) => Container(
        decoration: _card(12),
        padding: const EdgeInsets.fromLTRB(5, 5, 9, 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: inkColor, width: 2),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: double.infinity,
                color: HaruColors.stamp,
                alignment: Alignment.center,
                child: Text(DateFormat.MMM(loc).format(now), style: _ink.copyWith(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              Text('${now.day}', style: _ink.copyWith(fontSize: 20, fontWeight: FontWeight.bold)),
            ]),
          ),
          const SizedBox(width: 7),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: '$wd ', style: TextStyle(color: wdColor, fontWeight: FontWeight.bold)),
              TextSpan(text: time),
            ]), style: _ink.copyWith(fontSize: 13)),
            const SizedBox(height: 3),
            _seeds(),
          ]),
        ]),
      );

  // 나: 천장에서 줄로 내려온 나무 팻말, 아래 작은 씨앗 팻말.
  Widget _sign(DateTime now, String loc, bool ko, String time, String wd) {
    Widget ropes(double gap, double h) => SizedBox(
          width: gap,
          height: h,
          child: const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_Rope(), _Rope()]),
        );
    BoxDecoration wood(Color c) => BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: inkColor, width: 2),
          boxShadow: const [BoxShadow(offset: Offset(0, 2), color: inkColor)],
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ropes(64, 9),
      Container(
        decoration: wood(const Color(0xFFE9B872)),
        padding: const EdgeInsets.fromLTRB(11, 4, 11, 5),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${DateFormat.MMMd(loc).format(now)} $wd', style: _ink.copyWith(fontSize: 12.5)),
          Text(time, style: _ink.copyWith(fontSize: 16, fontWeight: FontWeight.bold)),
        ]),
      ),
      ropes(40, 6),
      Container(
        decoration: wood(const Color(0xFFF6DDAE)),
        padding: const EdgeInsets.fromLTRB(8, 2, 9, 3),
        child: _seeds(icon: 20, font: 13),
      ),
    ]);
  }

  // 다: 한 줄짜리 얇은 막대.
  Widget _pill(DateTime now, String time, String wd, Color wdColor) => Container(
        decoration: _card(14),
        padding: const EdgeInsets.fromLTRB(10, 3, 10, 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: '${now.month}.${now.day} '),
            TextSpan(text: wd, style: TextStyle(color: wdColor, fontWeight: FontWeight.bold)),
            TextSpan(text: '  $time'),
          ]), style: _ink.copyWith(fontSize: 13)),
          Container(width: 2, height: 14, margin: const EdgeInsets.symmetric(horizontal: 8), color: HaruColors.line),
          _seeds(icon: 20, font: 13),
        ]),
      );
}

class _Rope extends StatelessWidget {
  const _Rope();
  @override
  Widget build(BuildContext context) => Container(width: 3, color: const Color(0xFFC79A63));
}
