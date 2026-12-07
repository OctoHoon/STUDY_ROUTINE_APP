/// 캐릭터 종. 종마다 진화에 필요한 햇살 배율이 다르다.
enum Species {
  rabbit('토끼', '쉬움', 1.0),
  cat('고양이', '보통', 1.5),
  slime('슬라임', '어려움', 2.5);

  const Species(this.label, this.difficulty, this.multiplier);

  final String label;
  final String difficulty;
  final double multiplier;

  /// 알→아기, 아기→성장, 성장→완전체에 필요한 누적 햇살(배율 1.0 기준).
  static const List<int> baseThresholds = [300, 3000, 12000];
  static const List<String> stageNames = ['알', '아기', '성장', '완전체'];

  List<int> get thresholds =>
      baseThresholds.map((t) => (t * multiplier).round()).toList();

  /// 누적 햇살로 단계(0=알 … 3=완전체)를 구한다.
  int stageFor(int sunshine) {
    var stage = 0;
    for (final t in thresholds) {
      if (sunshine >= t) stage++;
    }
    return stage;
  }

  /// 다음 단계까지의 진행률(0~1). 완전체면 1.
  double progressFor(int sunshine) {
    final stage = stageFor(sunshine);
    if (stage >= thresholds.length) return 1;
    final lo = stage == 0 ? 0 : thresholds[stage - 1];
    final hi = thresholds[stage];
    return (sunshine - lo) / (hi - lo);
  }

  int? nextThreshold(int sunshine) {
    final stage = stageFor(sunshine);
    return stage >= thresholds.length ? null : thresholds[stage];
  }

  static Species fromName(String name) =>
      Species.values.firstWhere((s) => s.name == name, orElse: () => Species.rabbit);
}
