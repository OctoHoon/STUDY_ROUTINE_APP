import 'models.dart';
import '../l10n/tr.dart';
/// 특별한 날: 내 생일, 펫과 함께한 기념일(100일·1년…), 명절. 서버 없이 기기 날짜로 정한다.
class DayEvent {
  const DayEvent({required this.id, required this.emoji, required this.title, required this.line, required this.seeds});

  /// 해마다 한 번만 선물을 받도록 쓰는 이름(같은 해 같은 id는 한 번).
  final String id;
  final String emoji;
  final String title;
  final String line;
  final int seeds;
}

/// 음력 명절(양력 날짜). 한국천문연구원 역서 기준, 해마다 덧붙인다.
const _seollal = {'2027-02-07', '2028-01-27'};
const _chuseok = {'2027-09-15', '2028-10-03'};

bool _batchim(String w) {
  if (w.isEmpty) return false;
  final c = w.codeUnitAt(w.length - 1);
  return c >= 0xAC00 && c <= 0xD7A3 && (c - 0xAC00) % 28 != 0;
}

String _ga(String w) => w + (_batchim(w) ? tr('이') : tr('가'));
String _wa(String w) => w + (_batchim(w) ? tr('과') : tr('와'));

String _k(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// [day]의 특별한 날(여럿이면 생일 > 펫 기념일 > 명절 순). [birthday]는 'MM-DD', [petSince]는 'yyyy-MM-dd'.
DayEvent? eventOn(DateTime day, {String? birthday, String? petSince, required String petName}) {
  final key = _k(day);
  final md = key.substring(5);
  // 2월 29일은 윤년이 아니면 28일에 챙긴다.
  final leapDay = md == '02-28' && DateTime(day.year, 2, 29).month != 2;
  bool isOn(String d) => d == md || (leapDay && d == '02-29');
  if (birthday != null && isOn(birthday)) {
    return DayEvent(
      id: 'birthday',
      emoji: '🎂',
      title: tr('생일 축하해!'),
      line: tr('오늘은 네가 태어난 날! {p0|이} 케이크를 준비했어. 태어나 줘서 고마워!', {'p0': petName}),
      seeds: 300,
    );
  }
  if (petSince != null) {
    final since = DateTime.tryParse(petSince);
    if (since != null) {
      final days = daysBetween(since, day);
      final years = day.year - since.year;
      if (years >= 1 && isOn(petSince.substring(5))) {
        return DayEvent(
          id: 'pet-year',
          emoji: '🎉',
          title: tr('함께한 지 {p0}년!', {'p0': years}),
          line: tr('{p0|과} 함께한 지 벌써 {p1}년이야. 앞으로도 잘 부탁해!', {'p0': petName, 'p1': years}),
          seeds: 300,
        );
      }
      for (final n in const [100, 200, 300]) {
        if (days == n) {
          return DayEvent(id: 'pet-$n', emoji: '💐', title: tr('함께한 지 {p0}일!', {'p0': n}), line: tr('{p0|과} 만난 지 {p1}일째! 매일 와 줘서 고마워.', {'p0': petName, 'p1': n}), seeds: n);
        }
      }
    }
  }
  if (md == '01-01') {
    return DayEvent(id: 'newyear', emoji: '🌅', title: tr('새해 복 많이 받아!'), line: tr('새해 첫날! 올해도 한 걸음씩 같이 가자.'), seeds: 200);
  }
  if (_seollal.contains(key)) {
    return DayEvent(id: 'seollal', emoji: '🧧', title: tr('설날이야!'), line: tr('떡국 먹고 한 살 더! 세뱃돈 대신 씨앗 받아 줘.'), seeds: 200);
  }
  if (_chuseok.contains(key)) {
    return DayEvent(id: 'chuseok', emoji: '🌕', title: tr('한가위 보름달!'), line: tr('보름달처럼 넉넉한 하루 보내. 송편 대신 씨앗 줄게!'), seeds: 200);
  }
  if (md == '12-25') {
    return DayEvent(id: 'christmas', emoji: '🎄', title: tr('메리 크리스마스!'), line: tr('오늘은 크리스마스! 착하게 기록한 너에게 선물이야.'), seeds: 200);
  }
  return null;
}
