import '../l10n/tr.dart';
import 'mood.dart';

/// 펫이 번갈아 하는 말. 시간대·기분·목표·단계에 따라 고른다(벌칙·잔소리 없이 다정하게).
class ChatterContext {
  const ChatterContext({
    required this.mood,
    required this.hour,
    required this.stage,
    required this.lastStage,
    required this.creditedToday,
    required this.goalMinutes,
    required this.tasksLeft,
    required this.streak,
    required this.canStamp,
    required this.snacksLeft,
    this.freeSnack = false,
    this.seed = false,
  });

  /// 0단계가 알이 아니라 씨앗(새싹이).
  final bool seed;
  final Mood mood;
  final int hour;
  final int stage, lastStage;
  final int creditedToday, goalMinutes;

  /// 오늘 목표를 아직 못 채운 할 일 수.
  final int tasksLeft;
  final int streak;
  final bool canStamp;
  final int snacksLeft;

  /// 오늘 무료 간식을 아직 안 받았나.
  final bool freeSnack;
}

String _hm(int m) => m >= 60 ? tr('{p0}시간{p1}', {'p0': m ~/ 60, 'p1': m % 60 == 0 ? '' : tr(' {p0}분', {'p0': m % 60})}) : tr('{p0}분', {'p0': m});

List<String> petLines(ChatterContext c) {
  final out = <String>[c.mood.line];
  final h = c.hour;
  if (c.stage == 0 && c.seed) {
    out.addAll([tr('(흙 속에서 꼼지락꼼지락…)'), tr('햇살 받으면 금방 싹이 틀 거야!'), tr('물 주는 마음, 다 느껴져. 고마워!')]);
    return out;
  }
  if (c.stage == 0) {
    out.addAll([tr('(알 속에서 꼼지락꼼지락…)'), tr('톡톡! 빨리 나가고 싶어!'), tr('따뜻하게 품어 주는 거 알아. 고마워!')]);
    return out;
  }
  if (c.mood == Mood.resting) {
    out.addAll([tr('쉬는 날엔 푹 쉬는 게 일이야.'), tr('내일 다시 힘내자!')]);
    return out;
  }
  // 시간대
  if (h >= 5 && h < 10) {
    out.addAll([tr('좋은 아침! 오늘도 화이팅!'), tr('아함… 아직 조금 졸려.'), tr('아침 햇살 좋다~')]);
  } else if (h >= 11 && h < 14) {
    out.addAll([tr('점심은 맛있게 먹었어?'), tr('밥 먹고 조금만 쉬었다 하자!')]);
  } else if (h >= 14 && h < 17) {
    out.add(tr('오후엔 졸리니까 스트레칭 한 번!'));
  } else if (h >= 17 && h < 19) {
    out.add(tr('창밖 노을 좀 봐! 예쁘다.'));
  } else if (h >= 19 && h < 23) {
    out.addAll([tr('오늘 하루 어땠어?'), tr('밤하늘에 별이 떴어!')]);
  } else {
    out.addAll([tr('너무 늦게까지 무리하지 마…'), tr('나 먼저 졸려… 하암.'), tr('내일의 너도 응원할게.')]);
  }
  // 목표
  if (c.goalMinutes > 0) {
    final left = c.goalMinutes - c.creditedToday;
    if (left <= 0) {
      out.addAll([tr('오늘 목표 달성! 너 정말 최고야!'), tr('목표 채운 날은 나도 춤추고 싶어!')]);
      if (c.tasksLeft > 0) out.add(tr('할 일 {p0}개만 더 채우면 완벽한 하루야!', {'p0': c.tasksLeft}));
    } else if (c.creditedToday > 0) {
      out.add(tr('목표까지 {p0} 남았어. 같이 하자!', {'p0': _hm(left)}));
    } else if (h >= 9) {
      out.add(tr('5분만 해도 충분해. 하나 시작해 볼까?'));
    }
  }
  if (c.canStamp && (h >= 19 || h < 4)) out.add(tr('자기 전에 하루 마감 도장 쾅 찍어 줘!'));
  if (c.streak >= 3) out.add(tr('벌써 {p0}일째 함께야! 고마워.', {'p0': c.streak}));
  if (c.snacksLeft > 0 && h >= 15 && h < 18) out.add(tr('배고파… 간식 하나 줄래?'));
  if (c.freeSnack && h >= 6) out.add(tr('오늘 새싹 비스킷 공짜래! 상점에 있어~'));
  if (c.stage == c.lastStage) out.add(tr('다 자랐어도 너랑 노는 게 제일 좋아!'));
  // 아무 때나 하는 다정한 말(같은 말만 되풀이하지 않게).
  out.addAll([
    tr('물 한 잔 마시고 하자!'),
    tr('허리 쭉! 자세 바르게~'),
    tr('작은 걸음도 걸음이야.'),
    tr('어제보다 조금만 더, 그거면 돼.'),
    tr('쉬는 것도 실력이야.'),
    tr('너랑 있으면 시간이 금방 가.'),
  ]);
  // 가끔 사용 팁
  out.addAll([tr('나를 톡 쓰다듬어 줘!'), tr('꾹 누르면 나를 옮길 수 있어.')]);
  return out;
}

/// 혼자 놀 때 하는 말.
String idlePlayLine(String kind) => switch (kind) {
      'study' => tr('심심해서 책상에서 공부 놀이 중!'),
      'exercise' => tr('혼자 운동 중이야. 영차영차!'),
      _ => tr('책 좀 읽어야지~'),
    };
