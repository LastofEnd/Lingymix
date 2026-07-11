import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/db.dart';
import 'i18n/app_i18n.dart';
import 'screens/home_shell.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await AppDb.instance.db;

  final themeCtrl = await ThemeController.load();
  final i18nCtrl = await AppI18nController.load();

  runApp(
    LingyMixApp(
      themeCtrl: themeCtrl,
      i18nCtrl: i18nCtrl,
    ),
  );
}

class LingyMixApp extends StatelessWidget {
  final ThemeController themeCtrl;
  final AppI18nController i18nCtrl;

  const LingyMixApp({
    super.key,
    required this.themeCtrl,
    required this.i18nCtrl,
  });

  ThemeData _light(Color seed) {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: seed,
      brightness: Brightness.light,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }

  ThemeData _dark(Color seed) {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: seed,
      brightness: Brightness.dark,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeCtrl,
      child: AppI18nScope(
        controller: i18nCtrl,
        child: AnimatedBuilder(
          animation: Listenable.merge([themeCtrl, i18nCtrl]),
          builder: (context, _) {
            final seed = themeCtrl.seedColor;
            final mode = themeCtrl.mode;
            final scale = themeCtrl.textScale;

            return MaterialApp(
              title: i18nCtrl.t('app.title'),
              debugShowCheckedModeBanner: false,
              theme: _light(seed),
              darkTheme: _dark(seed),
              themeMode: mode,
              themeAnimationDuration: const Duration(milliseconds: 240),
              themeAnimationCurve: Curves.easeInOut,
              builder: (context, child) {
                final mediaQuery = MediaQuery.of(context);
                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const HomeShell(),
            );
          },
        ),
      ),
    );
  }
}
