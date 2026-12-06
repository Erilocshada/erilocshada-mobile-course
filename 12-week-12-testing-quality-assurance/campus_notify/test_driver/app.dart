import 'package:flutter_driver/driver_extension.dart';
import 'package:campus_notify/main.dart' as app;

/// Target app untuk harness profiling minggu 11 (flutter drive --profile).
Future<void> main() async {
  enableFlutterDriverExtension();
  await app.main();
}
