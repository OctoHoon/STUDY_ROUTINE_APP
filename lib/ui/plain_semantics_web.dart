import 'package:flutter/widgets.dart';

/// 웹(시험판)에서는 기본 연결을 그대로 쓴다. 폰 앱은 plain_semantics.dart.
class HaruBinding {
  static void ensureInitialized() => WidgetsFlutterBinding.ensureInitialized();
}
