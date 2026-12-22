import '../l10n/tr.dart';
import 'models.dart';

/// 진화 갈래. 어린이 → 청소년이 될 때 그동안 가장 많이 기록한 분류로 정해진다.
/// 사용자는 어떤 모습이 나올지 미리 알 수 없다.
TaskCategory decideBranch(Map<TaskCategory, int> minutesByCategory) {
  var best = TaskCategory.study;
  var bestMin = -1;
  for (final c in TaskCategory.values) {
    final m = minutesByCategory[c] ?? 0;
    if (m > bestMin) {
      best = c;
      bestMin = m;
    }
  }
  return best;
}

extension BranchLabel on TaskCategory {
  /// 갈래 이름(임시). 그림이 정해지면 종마다 고유 이름을 붙인다.
  String get branchLabel => switch (this) {
        TaskCategory.study => tr('공부벌레'),
        TaskCategory.exercise => tr('운동왕'),
        TaskCategory.hobby => tr('예술가'),
        TaskCategory.life => tr('살림꾼'),
      };
}
