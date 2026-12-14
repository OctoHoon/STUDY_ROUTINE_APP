/// 캐릭터 종. 종마다 진화에 필요한 햇살 배율이 다르다.
enum Species {
  rabbit('토끼', '쉬움', 1.0),
  cat('고양이', '보통', 1.5),
  shihtzu('시츄', '보통', 1.5),
  octopus('문어', '어려움', 2.5);

  const Species(this.label, this.difficulty, this.multiplier);

  final String label;
  final String difficulty;
  final double multiplier;

  /// 알→아기→어린이→청소년→어른에 필요한 누적 햇살(배율 1.0 기준).
  /// 기록 1시간 / 10시간 / 50시간 / 200시간. 알은 첫날 바로 깬다.
  static const List<int> baseThresholds = [60, 600, 3000, 12000];
  static const List<String> stageNames = ['알', '아기', '어린이', '청소년', '어른'];

  /// 이 단계에 처음 오를 때 진화 갈래가 정해진다(어린이 → 청소년).
  static const int branchStage = 3;
  static const int adultStage = 4;

  List<int> get thresholds =>
      baseThresholds.map((t) => (t * multiplier).round()).toList();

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

  /// 알에서 어른까지 필요한 기록 시간(햇살 1 = 기록 1분).
  int get hoursToAdult => (thresholds.last / 60).round();

  int? nextThreshold(int sunshine) {
    final stage = stageFor(sunshine);
    return stage >= thresholds.length ? null : thresholds[stage];
  }

  /// 햇살(=기록 분)을 "약 N시간"·"N분"으로.
  static String timeForSunshine(int sunshine) =>
      sunshine < 60 ? '$sunshine분' : '약 ${(sunshine / 60).ceil()}시간';

  /// 예전 저장본의 'slime'은 문어로 바꿔 읽는다(슬라임은 문어로 교체됨).
  static Species fromName(String name) {
    final n = name == 'slime' ? 'octopus' : name;
    return Species.values.firstWhere((s) => s.name == n, orElse: () => Species.rabbit);
  }
}
