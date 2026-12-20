import 'package:haru_sprout/ui/keep_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/fortunes.dart';
import 'package:haru_sprout/domain/species.dart';
import 'package:haru_sprout/ui/screens/fruit_screen.dart';

void main() {
  testWidgets('앨범 열매 글귀: 비었을 때 안내, 모으면 새것부터 보인다', (t) async {
    final c = AppController(storage: MemoryStorage(), clock: () => DateTime(2026, 12, 7, 9));
    await c.load();
    await c.onboard(goal: 'x', species: Species.sprout, petName: '');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: FruitScreen(controller: c))));
    expect(find.byKey(const Key('fruitEmpty')), findsOneWidget);
    c.state.fortunes['2026-12-05'] = 0;
    c.state.fortunes['2026-12-06'] = 1;
    c.notifyListeners();
    await t.pump();
    expect(find.text('2개'), findsOneWidget);
    expect(find.text(niceLines(fortunes[1])), findsOneWidget);
    expect(t.getTopLeft(find.text(niceLines(fortunes[1]))).dy < t.getTopLeft(find.text(niceLines(fortunes[0]))).dy, isTrue);
  });
}
