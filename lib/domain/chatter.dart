import '../l10n/tr.dart';
import 'mood.dart';
import 'species.dart';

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
    this.species,
  });

  /// 종마다 다른 말을 고르는 데 쓴다.
  final Species? species;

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
  if (c.species case final sp?) out.addAll(speciesLines(sp));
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
      _ => tr('흥얼흥얼~ 혼자서도 신나!'),
    };

/// 쓰다듬을 때 번갈아 하는 말.
List<String> petTapLines() => [
      tr('헤헤, 좋아!'),
      tr('간지러워~'),
      tr('한 번만 더!'),
      tr('손이 따뜻해!'),
      tr('나도 네가 좋아!'),
      tr('오늘도 와 줬구나!'),
    ];

/// 너무 많이 찔렀을 때.
String get sulkLine => tr('흥! 그만 찔러…');

/// 알(씨앗)을 톡톡 두드렸을 때.
List<String> eggTapLines({bool seed = false}) => seed
    ? [tr('(흙이 살짝 들썩였어요)'), tr('(뿌리를 꼼지락꼼지락…)'), tr('(간질간질한가 봐요)')]
    : [tr('(안에서 톡톡! 대답이 왔어요)'), tr('(알이 따뜻해졌어요)'), tr('(귀를 대니 콩닥콩닥…)')];

/// 기록하는 동안 하는 말. 몇 분째인지에 따라 바뀌고, 30분마다 한 번 칭찬한다.
/// [seed](시작한 시각의 분)에 따라 첫마디가 달라진다. 집에 없는 가구를 사 달라는 말은 하지 않는다(1-2 사용자).
String activityLine(String kind, int minutes, {int seed = 0}) {
  if (minutes >= 30 && minutes % 30 < 2) {
    return tr('벌써 {p0}째야! 대단해!', {'p0': _hm(minutes - minutes % 30)});
  }
  final lines = switch (kind) {
    'study' => [tr('집중 중… 방해 금지!'), tr('사각사각… 잘 되고 있어!'), tr('모르는 건 천천히, 괜찮아.'), tr('나도 옆에서 열심히 할게!')],
    'exercise' => [tr('헉헉, 같이 운동해요!'), tr('하나 둘, 하나 둘!'), tr('땀 나는 만큼 튼튼해져!'), tr('숨 고르고, 물도 한 모금!')],
    'hobby' => [tr('오늘도 즐겁게!'), tr('흥얼흥얼~ 이 시간이 좋아!'), tr('좋아하는 걸 하는 얼굴, 멋져!'), tr('조금씩 느는 게 보여!')],
    _ => [tr('하나씩 해치우자!'), tr('착착! 손이 빠른걸?'), tr('끝나면 개운할 거야~'), tr('네 덕분에 하루가 반짝해!')],
  };
  return lines[(minutes ~/ 4 + seed) % lines.length];
}

/// 종마다 다른 말.
List<String> speciesLines(Species s) => switch (s) {
      Species.rabbit => [tr('당근 케이크도 채소 맞지?'), tr('귀를 쫑긋! 네 발소리 들었어.')],
      Species.cat => [tr('아이스크림은 녹기 전에, 할 일은 미루기 전에!'), tr('골골골… 여기가 제일 편해.')],
      Species.shihtzu => [tr('꼬리가 멋대로 흔들려! 네가 와서 그래.'), tr('산책 갈까? 집 안 한 바퀴도 좋아!')],
      Species.octopus => [tr('다리가 많아도 할 일은 하나씩!'), tr('먹물로 네 이름을 써 볼까?')],
      Species.snowman => [tr('난 시원한 게 좋아. 창문 열까?'), tr('눈덩이도 굴리다 보면 커지더라!')],
      Species.frog => [tr('폴짝! 오늘도 한 뼘 더 뛰었어.'), tr('비 오는 날은 노래 부르는 날이야.')],
      Species.tree => [tr('나이테가 하나 더 생긴 것 같아!'), tr('반짝이는 하루를 하나씩 걸어 두자.')],
      Species.jelly => [tr('둥실둥실… 급할 땐 힘을 빼 봐.'), tr('비눗방울 안에 소원을 넣어 뒀어!')],
      Species.reindeer => [tr('길이 어두우면 내 코를 봐!'), tr('선물은 매일 조금씩 준비하는 거야.')],
      Species.penguin => [tr('뒤뚱뒤뚱, 그래도 앞으로 가고 있어!'), tr('따뜻한 코코아 한 잔 어때?')],
      Species.bear => [tr('흥, 네가 온 걸 기다린 건 아니거든?'), tr('공주도 할 일은 스스로 한단다!')],
      Species.witch => [tr('수리수리… 미루는 마음아, 사라져라!'), tr('내 마법의 비밀은 매일 연습이야.')],
      Species.turtle => [tr('느려도 멈추지 않으면 돼.')],
      Species.seasons => [tr('계절은 서두르지 않아도 꼭 와.'), tr('잎사귀마다 네 하루가 담겨 있어.')],
      Species.star => [tr('작아도 반짝이고 있어.')],
      Species.dragon => [tr('폭포도 한 물결씩 오르는 거야.'), tr('비늘이 하나 더 반짝이는 것 같아!')],
      Species.tiger => [tr('어흥! …아니, 에헴. 글공부 중이라네.'), tr('배우고 때때로 익히니 즐겁구나!')],
      Species.sprout => [tr('햇살이 좋아서 잎이 쭉쭉!'), tr('물 한 모금, 햇살 한 줌이면 충분해.')],
    };
