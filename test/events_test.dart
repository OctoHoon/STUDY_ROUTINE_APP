import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sprout/data/app_controller.dart';
import 'package:haru_sprout/data/storage.dart';
import 'package:haru_sprout/domain/events.dart';
import 'package:haru_sprout/domain/fortunes.dart';
import 'package:haru_sprout/domain/species.dart';

void main() {
  test('특별한 날: 생일 > 펫 기념일 > 명절, 조사도 맞춘다', () {
    expect(eventOn(DateTime(2027, 3, 9), birthday: '03-09', petName: '구름')!.id, 'birthday');
    expect(eventOn(DateTime(2027, 3, 9), birthday: '03-09', petName: '구름')!.line, contains('구름이 케이크'));
    expect(eventOn(DateTime(2027, 12, 15), petSince: '2026-12-15', petName: '콩')!.title, '함께한 지 1년!');
    expect(eventOn(DateTime(2027, 3, 25), petSince: '2026-12-15', petName: '콩')!.id, 'pet-100');
    expect(eventOn(DateTime(2027, 2, 7), petName: '콩')!.id, 'seollal');
    expect(eventOn(DateTime(2027, 9, 15), petName: '콩')!.id, 'chuseok');
    expect(eventOn(DateTime(2026, 12, 25), petName: '콩')!.id, 'christmas');
    expect(eventOn(DateTime(2026, 12, 24), petName: '콩'), isNull);
  });

  test('특별한 날 선물은 해마다 한 번, 열매 글귀는 겹치지 않게 고른다', () async {
    var now = DateTime(2026, 12, 25, 10);
    final c = AppController(storage: MemoryStorage(), clock: () => now);
    await c.load();
    await c.onboard(goal: '꾸준히', species: Species.cat, petName: '구름');
    expect(c.state.petSince, '2026-12-25');
    expect(c.eventGiftReady, isTrue);
    final before = c.state.seeds;
    expect(await c.claimEvent(), 200);
    expect(c.state.seeds, before + 200);
    expect(c.eventGiftReady, isFalse);
    expect(await c.claimEvent(), 0);

    final seen = <String>{};
    for (var i = 0; i < 20; i++) {
      final f = await c.takeFortune('2026-12-${(i + 1).toString().padLeft(2, '0')}');
      expect(fortunes, contains(f));
      seen.add(f);
    }
    expect(seen.length, 20); // 다 볼 때까지 겹치지 않음
    expect(await c.takeFortune('2026-12-01'), c.fortuneOn('2026-12-01')); // 같은 날은 같은 글귀
    expect(c.fortuneLog.first.$1, '2026-12-20');
  });
}
