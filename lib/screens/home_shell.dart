import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import 'app_settings_screen.dart';
import 'db_screen.dart';
import 'history_list_screen.dart';
import 'import_export_screen.dart';
import 'training_setup_screen.dart';
import 'user_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  String _title(BuildContext context) {
    if (_index == 0) return context.t('nav.training');
    if (_index == 1) return context.t('nav.database');
    return context.t('nav.user');
  }

  Widget _page() {
    if (_index == 0) return const TrainingSetupScreen();
    if (_index == 1) return const DbScreen();
    return const UserScreen();
  }

  Future<void> _openMenu(String value) async {
    if (value == 'settings') {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AppSettingsScreen()),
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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title(context)),
        actions: [
          PopupMenuButton<String>(
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'settings',
                child: Text(ctx.t('nav.settings')),
              ),
              PopupMenuItem(
                value: 'history',
                child: Text(ctx.t('nav.history')),
              ),
              PopupMenuItem(
                value: 'io',
                child: Text(ctx.t('nav.importExport')),
              ),
            ],
            onSelected: _openMenu,
          ),
        ],
      ),
      body: _page(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.school),
            label: context.t('nav.training'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.storage),
            label: context.t('nav.database'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_rounded),
            label: context.t('nav.user'),
          ),
        ],
      ),
    );
  }
}
