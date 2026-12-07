import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/app_controller.dart';
import 'data/storage.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko');
  final controller = AppController(storage: PrefsStorage());
  await controller.load();
  runApp(HaruApp(controller: controller));
}
