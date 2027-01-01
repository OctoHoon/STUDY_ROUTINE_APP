/// 한글은 글자마다 줄이 바뀔 수 있어 "부탁 / 해!"처럼 낱말이 끊긴다.
/// 낱말 안 글자 사이에 줄 바꿈 막는 보이지 않는 글자(U+2060)를 넣어 띄어쓰기에서만 줄이 바뀌게 한다.
/// 영어처럼 원래 띄어쓰기에서만 줄이 바뀌는 글에는 넣지 않는다.
String keepWords(String s) {
  final b = StringBuffer();
  final runes = s.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    b.writeCharCode(runes[i]);
    if (i + 1 < runes.length && !_space(runes[i]) && !_space(runes[i + 1]) && (_hangul(runes[i]) || _hangul(runes[i + 1]))) b.write('\u2060');
  }
  return b.toString();
}

/// [keepWords]가 넣은 보이지 않는 글자를 뺀 글(화면 읽어 주기용).
String plainWords(String s) => s.replaceAll('\u2060', '');

bool _hangul(int c) => (c >= 0xAC00 && c <= 0xD7A3) || (c >= 0x3131 && c <= 0x318E);

bool _space(int c) => c == 0x20 || c == 0x0A || c == 0x09;

/// 열매를 여는 창처럼 가운데 맞춘 짧은 글에 쓴다. 앨범·하루 기록의 칸에서는 [keepWords]만 써서 칸 너비대로 잇는다(1-1).
/// 열매 글귀처럼 짧은 글을 문장 끝(. ? !)에서 줄을 바꾸고, 긴 문장은 쉼표에서, 그래도 길면 가운데 띄어쓰기에서 나눈다.
/// 그다음 낱말이 끊기지 않게 [keepWords]를 씌운다.
String niceLines(String s) {
  // 영어 등 로마자는 글자가 좁아 한 줄을 더 길게(12-22, 영어 글귀가 서너 낱말씩 끊김).
  final ko = RegExp('[가-힣]').hasMatch(s);
  final max = ko ? 16 : 30, comma = ko ? 20 : 36;
  final sentences = s.trim().split(RegExp(r'(?<=[.?!])\s+'));
  final lines = <String>[];
  for (final t in sentences) {
    final i = t.indexOf(', ');
    if (t.length > comma && i >= 6 && t.length - i > 6) {
      lines
        ..add(t.substring(0, i + 1))
        ..add(t.substring(i + 2));
    } else {
      lines.add(t);
    }
  }
  return keepWords([for (final l in lines) ..._balance(l, max: max)].join('\n'));
}

/// 한 줄이 길면 가운데에 가장 가까운 띄어쓰기에서 나눠 두 줄 길이를 비슷하게 맞춘다(한 낱말만 남는 줄 막기).
List<String> _balance(String l, {int max = 16}) {
  if (l.length <= max) return [l];
  final mid = l.length / 2;
  // 쉼표·마침표 뒤 띄어쓰기는 조금 멀어도 그곳에서 나눈다("물 주는 마음, / 다 느껴져").
  double cost(int i) => (i - mid).abs() - (i > 0 && ',.!?…~'.contains(l[i - 1]) ? l.length * 0.3 : 0);
  var best = -1;
  for (var i = 0; i < l.length; i++) {
    if (l[i] == ' ' && (best < 0 || cost(i) < cost(best))) best = i;
  }
  if (best < 0) return [l];
  return [..._balance(l.substring(0, best), max: max), ..._balance(l.substring(best + 1), max: max)];
}

/// 말풍선용: 한 줄이 [max]자를 넘으면 가운데 띄어쓰기에서 나눠 줄 길이를 고르게(끝 낱말 하나만 내려가는 것 막기).
/// 한글이 없는 말(영어 등)은 글자가 좁아 한 줄에 더 많이 넣는다.
String bubbleLines(String s, {int? max}) {
  final m = max ?? (RegExp('[가-힣]').hasMatch(s) ? 13 : 24);
  return keepWords([for (final l in s.split('\n')) ..._balance(l, max: m)].join('\n'));
}

/// 받침에 맞춰 조사를 붙인다. 예: 구름이 → 구름이가, 콩 → 콩이.
int? _jong(String w) {
  if (w.isEmpty) return null;
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return null;
  return (c - 0xAC00) % 28;
}

String eunNeun(String w) => w + ((_jong(w) ?? 0) == 0 ? '는' : '은');
String eulReul(String w) => w + ((_jong(w) ?? 0) == 0 ? '를' : '을');
String iGa(String w) => w + ((_jong(w) ?? 0) == 0 ? '가' : '이');
String euro(String w) {
  final j = _jong(w);
  return w + (j == null || j == 0 || j == 8 ? '로' : '으로');
}
