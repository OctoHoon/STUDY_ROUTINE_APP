/// 한글은 글자마다 줄이 바뀔 수 있어 "부탁 / 해!"처럼 낱말이 끊긴다.
/// 낱말 안 글자 사이에 줄 바꿈 막는 보이지 않는 글자(U+2060)를 넣어 띄어쓰기에서만 줄이 바뀌게 한다.
String keepWords(String s) {
  final b = StringBuffer();
  final runes = s.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    b.writeCharCode(runes[i]);
    if (i + 1 < runes.length && !_space(runes[i]) && !_space(runes[i + 1])) b.write('\u2060');
  }
  return b.toString();
}

bool _space(int c) => c == 0x20 || c == 0x0A || c == 0x09;
