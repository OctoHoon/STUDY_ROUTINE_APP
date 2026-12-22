import '../l10n/tr.dart';
/// 캐릭터 기분. 벌칙이 아니라 표정과 대사로만 드러난다.
enum Mood {
  happy('오늘도 함께해서 좋아!'),
  normal('오늘은 뭐부터 해볼까?'),
  missedYou('어제는 조금 심심했어… 오늘 하나만 같이 할래?'),
  sulky('많이 보고 싶었어! 와줘서 정말 기뻐.'),
  resting('오늘은 푹 쉬는 날이야.'),
  comforted('괜찮아, 내일 같이 해보자.');

  const Mood(this.koLine);
  final String koLine;
  String get line => tr(koLine);
}

/// 기분을 정한다. 기록이 있으면 늘 기쁘고, 쉰 날이 길어도 혼내지 않는다.
Mood computeMood({
  required int todayMinutes,
  required int? daysSinceLastRecord,
  required bool isVacationToday,
  required bool gaveFeedbackToday,
}) {
  if (isVacationToday) return Mood.resting;
  if (todayMinutes > 0) return Mood.happy;
  if (gaveFeedbackToday) return Mood.comforted;
  if (daysSinceLastRecord == null || daysSinceLastRecord == 0) return Mood.normal;
  if (daysSinceLastRecord >= 3) return Mood.sulky;
  if (daysSinceLastRecord >= 2) return Mood.missedYou;
  return Mood.normal;
}

/// 포만감(0~100). 오늘 기록 2시간이면 가득 찬다. 비어도 불이익은 없다.
int fullnessFor(int todayMinutes) {
  final v = (todayMinutes * 100 / 120).round();
  return v > 100 ? 100 : v;
}
