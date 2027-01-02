import 'package:flutter/widgets.dart';

/// 앱이 켜져 있는 내내 살아 있는 화면 자리. 기록을 끝내면 기록 화면이 홈으로 바뀌어 그 화면의 context로는
/// 뒤이은 창(보상·보너스·졸업식)을 띄울 수 없다. 기다리기(await) 전에 이것을 받아 두고 쓴다.
BuildContext steadyContext(BuildContext context) => Navigator.of(context).context;
