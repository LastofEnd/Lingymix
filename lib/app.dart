import 'package:flutter/material.dart';
import 'i18n/app_i18n.dart';
import 'screens/home_screen.dart';

class TrainerApp extends StatelessWidget {
  const TrainerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.deepPurple);

    return MaterialApp(
      title: context.t('app.title'),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF8F7FB),
        canvasColor: const Color(0xFFF8F7FB),
        cardTheme: CardThemeData(
          elevation: 1.5,
          color: scheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outlineVariant.withOpacity(0.7)),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}