import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/database.dart';
import 'state/account_privacy.dart';
import 'state/app_state.dart';
import 'screens/app_shell.dart';

final appStateProvider = ChangeNotifierProvider<AppState>((ref) {
  throw UnimplementedError('AppState 需要在 main 中注入');
});

final themeProvider = StateProvider((ref) => ThemeMode.system);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await AppDatabase.open();
  final state = AppState(database);
  await state.load();
  final preferences = SharedPreferencesAsync();
  final savedTheme = await preferences.getString('theme');
  final accountCredential =
      await preferences.getString(AccountPrivacy.preferenceKey) ?? '';
  runApp(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => state),
        accountPrivacyProvider.overrideWith(
          (ref) =>
              AccountPrivacy(AccountPrivacy.saveCredential, accountCredential),
        ),
        themeProvider.overrideWith(
          (ref) =>
              ThemeMode.values
                  .where((mode) => mode.name == savedTheme)
                  .firstOrNull ??
              ThemeMode.system,
        ),
      ],
      child: const AccountingApp(),
    ),
  );
}

class AccountingApp extends ConsumerWidget {
  const AccountingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const seed = Color(0xFF3D7A62);
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(),
      ),
      cardTheme: const CardThemeData(margin: EdgeInsets.zero, elevation: 0),
    );
    return MaterialApp(
      title: '小鸽的账本',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: ref.watch(themeProvider),
      home: const AppShell(),
    );
  }
}
