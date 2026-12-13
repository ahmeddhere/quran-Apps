import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/sheet_body.dart';
import '../../../l10n/l10n.dart';
import '../../bookmarks/presentation/bookmark_provider.dart';
import '../../tags/presentation/tag_provider.dart';
import '../data/quran_backup_service.dart';
import '../domain/quran_backup.dart';

/// Settings → Advanced Options: back up and restore bookmarks the way Quran
/// for Android does — the same `quran_android.backup` JSON both ways, plus a
/// CSV copy that only goes out.
class AdvancedOptionsScreen extends StatefulWidget {
  const AdvancedOptionsScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const AdvancedOptionsScreen()),
  );

  @override
  State<AdvancedOptionsScreen> createState() => _AdvancedOptionsScreenState();
}

class _AdvancedOptionsScreenState extends State<AdvancedOptionsScreen> {
  /// True while an export or import runs, so a second tap cannot start
  /// another on top of it.
  bool _busy = false;

  QuranBackupService? get _service => context.read<QuranBackupService?>();

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export({required bool csv}) => _run(() async {
    final l10n = context.l10n;
    final service = _service;
    final File file;
    try {
      if (service == null) throw StateError('no backup service');
      file = csv ? await service.exportCsv() : await service.exportJson();
    } catch (error) {
      debugPrint('Backup export failed: $error');
      _say(l10n.backupExportError);
      return;
    }
    _say(l10n.backupExported(file.path));
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: csv ? 'text/csv' : null)],
        ),
      );
    } catch (error) {
      // The file is saved either way; a share sheet that fails to open is
      // not an export error.
      debugPrint('Backup share failed: $error');
    }
  });

  Future<void> _import() => _run(() async {
    final l10n = context.l10n;
    final bookmarks = context.read<BookmarkProvider>();
    final tags = context.read<TagProvider>();
    final service = _service;

    final QuranBackup backup;
    try {
      final picked = await FilePicker.pickFile();
      if (picked == null) return; // cancelled
      final text = utf8.decode(await picked.readAsBytes());
      backup = QuranBackup.decode(text);
    } catch (error) {
      debugPrint('Backup read failed: $error');
      _say(
        _isPermissionError(error)
            ? l10n.backupImportPermission
            : l10n.backupImportInvalid,
      );
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          [
            l10n.backupImportConfirm(
              backup.bookmarks.length,
              backup.tags.length,
            ),
            if (backup.hasAppData) l10n.backupImportConfirmExtras,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupImportAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      if (service == null) throw StateError('no backup service');
      await service.restore(backup);
    } catch (error) {
      debugPrint('Backup restore failed: $error');
      _say(l10n.backupImportInvalid);
      return;
    }
    if (!backup.hasAppData) {
      await Future.wait([bookmarks.reload(), tags.reload()]);
      _say(l10n.backupImportDone);
      return;
    }
    // Notes, sessions, Tasbih and the rest are held in memory by providers
    // all over the app, and some of them write back what they hold. Rather
    // than reload each one — and risk one writing stale state over the
    // restore — the app closes and the next launch reads it all fresh, the
    // same way the startup guard ends a launch.
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Text(l10n.backupImportRestart),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonOk),
          ),
        ],
      ),
    );
    exit(0);
  });

  static bool _isPermissionError(Object error) {
    if (error is FileSystemException) {
      final code = error.osError?.errorCode;
      // EPERM / EACCES on Android and the other Unixes; ERROR_ACCESS_DENIED
      // on Windows.
      return code == 1 || code == 13 || code == 5;
    }
    if (error is PlatformException) {
      final text = '${error.code} ${error.message}'.toLowerCase();
      return text.contains('permission') || text.contains('denied');
    }
    return error.toString().toLowerCase().contains('permission');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.advancedOptionsTitle)),
      body: SheetBody(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                l10n.backupSectionTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            ListTile(
              enabled: !_busy,
              leading: const Icon(
                FlutterRemix.upload_2_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.backupExportTitle),
              subtitle: Text(l10n.backupExportSubtitle),
              onTap: () => _export(csv: false),
            ),
            ListTile(
              enabled: !_busy,
              leading: const Icon(
                FlutterRemix.file_excel_2_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.backupExportCsvTitle),
              subtitle: Text(l10n.backupExportCsvSubtitle),
              onTap: () => _export(csv: true),
            ),
            ListTile(
              enabled: !_busy,
              leading: const Icon(
                FlutterRemix.download_2_line,
                size: AppIconSize.listInline,
              ),
              title: Text(l10n.backupImportTitle),
              subtitle: Text(l10n.backupImportSubtitle),
              onTap: _import,
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
