import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'experiences/shell_router.dart';
import 'l10n/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AcadoraApp()));
}

class AcadoraApp extends StatelessWidget {
  const AcadoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Acadora | آکادورا',
      debugShowCheckedModeBanner: false,
      theme: AcadoraTheme.lightTheme,
      darkTheme: AcadoraTheme.darkTheme,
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
}
