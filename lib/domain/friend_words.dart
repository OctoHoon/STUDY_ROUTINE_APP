// 친구에게 보이는 글(펫 이름·다짐·할 일 이름)에서 거친 말을 가린다. 내 화면의 내 글은 그대로 둔다.
// 완벽히 막는 장치가 아니라 첫 그물이다. 빠져나간 것은 신고·차단으로 다룬다.

/// 소문자·띄어쓰기 없는 꼴로 적는다. 흔한 낱말 속에 들어가는 짧은 말은 넣지 않는다(예: '시발점').
const _rough = [
  '씨발', '씨팔', '시팔', '씹새', '병신', '지랄', '개새끼', '개색기', '좆', '니애미', '느금마', '창녀', '걸레년', '섹스', '자살해', '죽어라',
  'fuck', 'shit', 'bitch', 'cunt', 'nigger', 'nigga', 'faggot', 'whore', 'slut', 'porn', 'killyourself',
];

/// 거친 말이 든 글이면 그 글자를 '♥'로 바꾼다. 사이에 끼운 띄어쓰기·기호도 함께 본다.
String softenWords(String s) {
  if (s.isEmpty) return s;
  var out = s;
  for (final w in _rough) {
    // 영어는 다른 낱말 속에 든 것(Scunthorpe 등)을 가리지 않게 낱말 첫머리만 본다.
    final head = w.codeUnitAt(0) < 128 ? '(?<![a-z])' : '';
    final gap = RegExp(head + w.split('').map(RegExp.escape).join(r'[\s\.\-_*~!1]*'), caseSensitive: false, unicode: true);
    out = out.replaceAllMapped(gap, (_) => '♥' * w.length);
  }
  return out;
}
