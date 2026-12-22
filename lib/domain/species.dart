import '../l10n/tr.dart';
/// 캐릭터 종. 종마다 진화에 필요한 햇살 배율이 다르다.
enum Species {
  rabbit('토끼', '쉬움', 1.0),
  cat('고양이', '쉬움', 1.0),
  shihtzu('시츄', '보통', 1.5),
  octopus('문어', '어려움', 2.0),
  // 12-15 추가 6종. 처음 고를 수는 없고 도감·해금용(해금 방식은 미정).
  snowman('눈사람', '아주 쉬움', 0.85, starter: false),
  frog('개구리', '보통', 1.2, starter: false),
  tree('트리', '보통', 1.7, starter: false),
  jelly('해파리', '어려움', 2.4, starter: false),
  reindeer('루돌프', '보통', 1.4, starter: false),
  penguin('펭귄', '아주 쉬움', 0.7, starter: false),
  // 12-15 사용자 스케치로 만든 공주 곰돌이.
  bear('곰돌이', '아주 어려움', 2.8, starter: false),
  // 12-15 사용자 스케치로 만든 뿔 달린 흑마녀 요정.
  witch('흑마녀', '아주 어려움', 3.2, starter: false),
  // 12-15 장기 알(약 1년): 매일 목표를 채워도 1년쯤 걸린다. 큰 단계 사이에 작은 변화 12번.
  turtle('거북이', '장기', 0.8, starter: false, ownThresholds: [480, 9600, 28800, 72000]),
  seasons('나무 정령', '장기', 1.0, starter: false, ownThresholds: [600, 13000, 26000, 39000, 52000, 64000, 77000, 90000], ownNames: [
    '도토리 알',
    '도토리',
    '벚꽃 아기',
    '꽃구름',
    '해바라기',
    '한여름 나무',
    '단풍',
    '겨울 나무',
    '사계절 정령',
  ]),
  star('아기별', '장기', 1.0, starter: false, ownThresholds: longThresholds),
  // 12-19 하늘색·흰 잉어가 용이 되는 9단계(사용자가 단계마다 고름). 나무 정령 기준의 1.2배.
  dragon('진주 용', '장기', 1.2, starter: false, ownThresholds: [720, 15600, 31200, 46800, 62400, 76800, 92400, 108000], ownNames: [
    '물결 알',
    '물방울 아기',
    '물방울 헬멧',
    '꼬리로 선 잉어',
    '뛰어오르는 잉어',
    '용이 되는 잉어',
    '아기 용',
    '무지개 용',
    '용왕',
  ]),
  // 12-20 서당 아이가 선비를 거쳐 임금이 되는 9단계(사용자가 단계 고름, 알·왕 모자는 Claude 추천안).
  tiger('선비 호랑이', '어려움', 1.9, starter: false, ownThresholds: [60, 400, 1200, 2600, 4500, 7000, 10000, 14000], ownNames: [
    '찹쌀떡 알',
    '포대기 아기',
    '댕기 아기',
    '서당 아이',
    '책 든 학동',
    '유생',
    '선비',
    '큰 선비',
    '호랑이 임금',
  ]),
  // 튜토리얼 캐릭터: 씨앗→새싹→꽃 3단계, 빨리 자란다(30분·5시간). 처음 캐릭터·해금 방식은 미정.
  sprout('새싹이', '튜토리얼', 1.0, starter: false, ownThresholds: [30, 300], ownNames: ['stage::씨앗', '새싹', '꽃']);

  const Species(this.koLabel, this.difficulty, this.multiplier,
      {this.starter = true, this.ownThresholds, this.ownNames});

  /// 이 종만의 진화 기준(없으면 공통 5단계).
  final List<int>? ownThresholds;
  final List<String>? ownNames;

  /// 이 종의 단계 이름.
  List<String> get names => ownNames == null ? [for (final n in stageNames) tr('stage::$n')] : [for (final n in ownNames!) tr(n)];

  /// 이 종의 마지막(다 자란) 단계 번호.
  int get lastStage => thresholds.length;

  /// 처음 시작할 때 고를 수 있는 종.
  final bool starter;

  static List<Species> get starters => values.where((s) => s.starter).toList();

  final String koLabel;
  String get label => tr(koLabel);
  final String difficulty;

  /// 화면에 보이는 키우기 난이도(번역).
  String get difficultyLabel => tr(difficulty);
  final double multiplier;

  /// 알→아기→어린이→청소년→어른에 필요한 누적 햇살(배율 1.0 기준).
  /// 기록 1시간 / 10시간 / 50시간 / 200시간. 알은 첫날 바로 깬다.
  // 12-17: 청소년→어른이 너무 길어(변화 없이 7주) 12000 → 7500.
  static const List<int> baseThresholds = [60, 600, 3000, 7500];
  static const List<String> stageNames = ['알', '아기', '어린이', '청소년', '어른'];

  /// 장기 알 진화 기준. 하루 약 230 햇살(목표 2시간 안팎)이면 어른까지 약 1년.
  static const List<int> longThresholds = [600, 12000, 36000, 90000];

  /// 장기 알인가.
  bool get isLong => difficulty == '장기';

  /// 상점에 파는 알인지. 장기 알은 그림을 다시 정한 것만 판다(12-15 사용자: 그림이 맘에 안 듦).
  bool get inShop => !isLong || this == Species.seasons || this == Species.dragon;

  /// 장기 알의 작은 변화 횟수(대략 한 달에 한 번).
  static const int longSteps = 12;

  /// 지금까지 지난 작은 변화 수(0~12). 장기 알이 아니면 0.
  int longStepFor(int sunshine) =>
      hasLongSteps ? (sunshine * longSteps ~/ thresholds.last).clamp(0, longSteps) : 0;

  /// 큰 단계 사이에 작은 변화가 있는 장기 알(9단계로 자라는 나무 정령은 단계가 많아 작은 변화가 없다).
  bool get hasLongSteps => isLong && thresholds.length <= 4;

  /// 이 단계에 처음 오를 때 진화 갈래가 정해진다(어린이 → 청소년).
  static const int branchStage = 3;
  static const int adultStage = 4;

  List<int> get thresholds =>
      ownThresholds ?? baseThresholds.map((t) => (t * multiplier).round()).toList();

  /// 누적 햇살로 단계(0=알 … 4=어른)를 구한다.
  int stageFor(int sunshine) {
    var stage = 0;
    for (final t in thresholds) {
      if (sunshine >= t) stage++;
    }
    return stage;
  }

  /// 다음 단계까지의 진행률(0~1). 어른이면 1.
  double progressFor(int sunshine) {
    final stage = stageFor(sunshine);
    if (stage >= thresholds.length) return 1;
    final lo = stage == 0 ? 0 : thresholds[stage - 1];
    final hi = thresholds[stage];
    return (sunshine - lo) / (hi - lo);
  }

  /// 상점에서 이 알을 사는 값(씨앗). 새싹이는 처음 받는 캐릭터라 팔지 않는다(0).
  /// 처음 4종은 싸게, 나중에 나온 종은 비싸게. 어려울수록 비싸다.
  /// 알 값: 오래 걸리는(더 화려한) 아이일수록 비싸다. 처음 4종은 싸게.
  int get eggPrice {
    if (this == sprout) return 0;
    if (isLong) return (3000 * multiplier / 100).round() * 100;
    final base = starter ? 300 : 1000;
    return ((base * multiplier) / 50).round() * 50;
  }

  int get hoursToAdult => (thresholds.last / 60).round();

  /// 이번 단계에서 모은 햇살과 이번 단계에 필요한 햇살(다 자랐으면 null). 예: (10, 20).
  (int, int)? stepProgress(int sunshine) {
    final stage = stageFor(sunshine);
    if (stage >= thresholds.length) return null;
    final lo = stage == 0 ? 0 : thresholds[stage - 1];
    return (sunshine - lo, thresholds[stage] - lo);
  }

  int? nextThreshold(int sunshine) {
    final stage = stageFor(sunshine);
    return stage >= thresholds.length ? null : thresholds[stage];
  }

  /// 햇살(=기록 분)을 "약 N시간"·"N분"으로.
  static String timeForSunshine(int sunshine) =>
      sunshine < 60 ? fmtHm(sunshine) : tr('약 {p0}시간', {'p0': (sunshine / 60).ceil()});

  /// 예전 저장본의 'slime'은 문어로 바꿔 읽는다(슬라임은 문어로 교체됨).
  static Species fromName(String name) {
    final n = name == 'slime' ? 'octopus' : name;
    return Species.values.firstWhere((s) => s.name == n, orElse: () => Species.rabbit);
  }
}
