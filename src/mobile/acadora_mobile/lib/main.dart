import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/flavor_config.dart';
import 'core/logging/app_logger.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/theme.dart';
import 'experiences/shell_router.dart';
import 'features/branding/application/branding_controller.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ثبت خطاهای فریم‌ورک فلاتر در AppLogger
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error(
      'FLUTTER_ERROR',
      details.exceptionAsString(),
      details.exception,
      details.stack,
    );
  };

  // ثبت خطاهای ناهمگام و پردازش نشده در سطح پلتفرم
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    AppLogger.error(
      'PLATFORM_ERROR',
      error.toString(),
      error,
      stack,
    );
    return true;
  };

  FlavorConfig.initializeFromEnvironment();
  runApp(const ProviderScope(child: AcadoraApp()));
}

class AcadoraApp extends ConsumerStatefulWidget {
  const AcadoraApp({super.key});

  @override
  ConsumerState<AcadoraApp> createState() => _AcadoraAppState();
}

class _AcadoraAppState extends ConsumerState<AcadoraApp> {
  @override
  void initState() {
    super.initState();
    // Start Push Notification service once on app startup
    Future.microtask(() {
      if (mounted) {
        ref.read(pushNotificationServiceProvider).initialize();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final brandingState = ref.watch(brandingControllerProvider);
    final primaryColor = _hexToColor(brandingState.selectedPrimaryHex);
    final secondaryColor = _hexToColor(brandingState.selectedSecondaryHex);
    final appTitle = FlavorConfig.current.appName;

    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: AcadoraTheme.createDynamicTheme(
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        brightness: Brightness.light,
      ),
      darkTheme: AcadoraTheme.createDynamicTheme(
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      locale: const Locale('fa', 'IR'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: ShellRouter(),
      ),
    );
  }

  static Color _hexToColor(String hexString) {
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
    buffer.write(hexString.replaceFirst('#', ''));
    return Color(int.parse(buffer.toString(), radix: 16));
  }
}
