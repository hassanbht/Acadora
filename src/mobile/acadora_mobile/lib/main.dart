import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/flavor_config.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/theme.dart';
import 'experiences/shell_router.dart';
import 'features/branding/application/branding_controller.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.initializeFromEnvironment();
  runApp(const ProviderScope(child: AcadoraApp()));
}

class AcadoraApp extends ConsumerWidget {
  const AcadoraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Start Firebase Push Notification listener asynchronously
    ref.read(pushNotificationServiceProvider).initialize();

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
