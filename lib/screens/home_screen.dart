import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import 'achievements_screen.dart';
import 'app_settings_screen.dart';
import 'db_screen.dart';
import 'history_list_screen.dart';
import 'import_export_screen.dart';
import 'training_setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  Widget _body() => _index == 0 ? const TrainingSetupScreen() : const DbScreen();

  String _title(BuildContext context) =>
      _index == 0 ? context.t('nav.training') : context.t('nav.database');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title(context)),
        actions: [
          PopupMenuButton<String>(
            itemBuilder: (ctx) => [
              PopupMenuItem(value: 'settings', child: Text(ctx.t('nav.settings'))),
              PopupMenuItem(value: 'history', child: Text(ctx.t('nav.history'))),
              PopupMenuItem(value: 'achievements', child: Text(ctx.t('nav.achievements'))),
              PopupMenuItem(value: 'io', child: Text(ctx.t('nav.importExport'))),
            ],
            onSelected: (value) async {
              if (value == 'settings') {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppSettingsScreen()),
                );
              } else if (value == 'achievements') {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AchievementsScreen()),
                );
              } else if (value == 'history') {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HistoryListScreen()),
                );
              } else if (value == 'io') {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ImportExportScreen()),
                );
              }
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              child: Text(
                context.t('nav.menu'),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              title: Text(context.t('nav.training')),
              leading: const Icon(Icons.school),
              selected: _index == 0,
              onTap: () {
                setState(() => _index = 0);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: Text(context.t('nav.database')),
              leading: const Icon(Icons.storage),
              selected: _index == 1,
              onTap: () {
                setState(() => _index = 1);
                Navigator.pop(context);
              },
            ),
            const Divider(),
            ListTile(
              title: Text(context.t('nav.settings')),
              leading: const Icon(Icons.settings),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AppSettingsScreen()),
                );
              },
            ),
            ListTile(
              title: Text(context.t('nav.history')),
              leading: const Icon(Icons.history),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HistoryListScreen()),
                );
              },
            ),
            ListTile(
              title: Text(context.t('nav.importExport')),
              leading: const Icon(Icons.import_export),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ImportExportScreen()),
                );
              },
            ),
          ],
        ),
      ),
      body: _body(),
    );
  }
}
