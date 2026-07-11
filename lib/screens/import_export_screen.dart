import 'package:flutter/material.dart';

import '../i18n/app_i18n.dart';
import '../repos/items_repo.dart';
import '../repos/sessions_repo.dart';
import '../services/import_export_service.dart';

class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    String? path;
    try {
      path = await ImportExportService.instance.exportItemsToFile();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('importExport.exportError', {'error': error}),
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }

    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('importExport.exportCanceled'))),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.t('importExport.exported', {'path': path}))),
    );
  }

  Future<void> _import({required bool clearBefore}) async {
    setState(() => _busy = true);
    var count = 0;
    try {
      count = await ImportExportService.instance.importFromTaggedJsonFile(
        clearBefore: clearBefore,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('importExport.importError', {'error': error}),
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.t('importExport.importedRecords', {'count': count}),
        ),
      ),
    );
  }

  Future<void> _clearHistory() async {
    setState(() => _busy = true);
    try {
      await SessionsRepo.instance.clearAll();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.t('importExport.historyCleared'))),
    );
  }

  Future<void> _exportAchievements() async {
    setState(() => _busy = true);
    try {
      final path = await ImportExportService.instance.exportAchievementsToFile();
      if (!mounted || path == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('importExport.achievementsSaved', {'path': path}),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importAchievements({required bool replaceAll}) async {
    setState(() => _busy = true);
    try {
      final count = await ImportExportService.instance.importAchievementsFromFile(
        replaceAll: replaceAll,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('importExport.achievementsImported', {'count': count}),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _countItems() async {
    final count = await ItemsRepo.instance.countAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.t('importExport.recordsCount', {'count': count})),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('nav.importExport'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.upload_file),
              label: Text(context.t('importExport.exportJson')),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : () => _import(clearBefore: false),
              icon: const Icon(Icons.download),
              label: Text(context.t('importExport.importAppend')),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _import(clearBefore: true),
              icon: const Icon(Icons.warning_amber),
              label: Text(context.t('importExport.importReplace')),
            ),
            const SizedBox(height: 18),
            Text(
              context.t('importExport.achievementsSection'),
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : _exportAchievements,
              icon: const Icon(Icons.emoji_events),
              label: Text(context.t('importExport.exportAchievements')),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : () => _importAchievements(replaceAll: false),
              icon: const Icon(Icons.emoji_events_outlined),
              label: Text(context.t('importExport.importAchievementsAppend')),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _importAchievements(replaceAll: true),
              icon: const Icon(Icons.warning_amber),
              label: Text(context.t('importExport.importAchievementsReplace')),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _countItems,
              icon: const Icon(Icons.info_outline),
              label: Text(context.t('importExport.countRecords')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _clearHistory,
              icon: const Icon(Icons.delete_sweep),
              label: Text(context.t('importExport.clearHistory')),
            ),
            const SizedBox(height: 14),
            Text(
              '${context.t('importExport.formatExample')}\n'
              '#en_word#\n'
              '${context.t('importExport.wordsExample')}\n\n'
              '#en_gap#\n'
              '${context.t('importExport.sentencesExample')}\n',
            ),
            if (_busy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}
