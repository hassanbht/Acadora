import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/flavor_config.dart';
import 'main.dart';

/// نقطه ورود اختصاصی برای کامپایل و اجرای طعم: آموزشگاه هنرهای تجسمی سیب
/// دستور اجرا:
/// flutter run --flavor seeb -t lib/main_seeb.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.initialize(FlavorConfig.seeb);
  runApp(const ProviderScope(child: AcadoraApp()));
}
