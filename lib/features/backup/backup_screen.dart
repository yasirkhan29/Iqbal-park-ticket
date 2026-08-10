import 'package:flutter/material.dart';

import '../../core/services/backup_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

/// Backup tab — create backups and manage the local backup file list.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<BackupFileInfo> _files = <BackupFileInfo>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  DateTime? _lastBackupAt;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<BackupFileInfo> files = await BackupService.listBackups();
      if (!mounted) return;
      setState(() {
        _files = files;
        _lastBackupAt = BackupService.lastBackupAt();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _createBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final BackupFileInfo created = await BackupService.createBackup(
        operatorName: widget.controller.operatorName,
      );
      if (!mounted) return;
      showGlassSnackBar(
        context,
        'Backup created: ${created.fileName}',
      );
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Backup failed: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(BackupFileInfo file) async {
    final bool? ok = await showGlassConfirmDialog(
      context,
      title: 'Restore backup?',
      message:
          'This replaces current local data with "${file.fileName}". '
          'Create a fresh backup first if you are unsure.',
      confirmLabel: 'Restore',
      destructive: true,
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService.restoreBackup(file.path);
      await widget.controller.loadFromHive();
      if (!mounted) return;
      showGlassSnackBar(context, 'Restored from ${file.fileName}');
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Restore failed: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(BackupFileInfo file) async {
    final bool? ok = await showGlassConfirmDialog(
      context,
      title: 'Delete backup?',
      message: 'Remove "${file.fileName}" from the backup list?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService.deleteBackup(file.path);
      if (!mounted) return;
      showGlassSnackBar(context, 'Backup deleted.');
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Delete failed: $error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Backup',
          subtitle:
              'Create local data backups and manage backup files in the list below.',
          icon: Icons.backup_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Backup Files',
              value: '${_files.length}',
              icon: Icons.folder_copy_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Last Backup',
              value: _lastBackupAt == null
                  ? 'Never'
                  : formatDateTimeCompact(_lastBackupAt!),
              icon: Icons.schedule_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Operator',
              value: widget.controller.operatorName,
              icon: Icons.person_outline,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const ReportSectionTitle(
                title: 'Backup Actions',
                subtitle:
                    'Backup includes orders, closings, reports, menu cache and settings.',
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassButton(
                      label: 'Create Backup',
                      icon: Icons.cloud_upload_outlined,
                      expand: true,
                      loading: _busy,
                      onPressed: _busy ? null : _createBackup,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassButton(
                      label: 'Refresh List',
                      icon: Icons.refresh,
                      tone: GlassButtonTone.secondary,
                      expand: true,
                      onPressed: _busy ? null : _refresh,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Backup Files',
                subtitle: _loading
                    ? 'Loading backup list…'
                    : _files.isEmpty
                        ? 'No backup files yet'
                        : '${_files.length} backup file(s) in list',
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ReportEmptyState(message: _error!)
              else if (_files.isEmpty)
                const ReportEmptyState(
                  message:
                      'No backups yet. Tap Create Backup to add the first file to this list.',
                  icon: Icons.backup_outlined,
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Backup File', flex: 4),
                    ReportTh('Created', flex: 3),
                    ReportTh('Size', flex: 2),
                    ReportTh('Actions', end: true, flex: 3),
                  ],
                ),
                Divider(height: 16, color: AppUi.border(context)),
                ..._files.map(_backupRow),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _backupRow(BackupFileInfo file) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: <Widget>[
              ReportTd(
                flex: 4,
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.insert_drive_file_outlined,
                      size: 18,
                      color: AppUi.muted(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        file.fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              ReportTd(
                flex: 3,
                Text(formatDateTime(file.createdAt)),
              ),
              ReportTd(
                flex: 2,
                Text(file.sizeLabel),
              ),
              ReportTd(
                flex: 3,
                end: true,
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: _busy ? null : () => _restore(file),
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('Restore'),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : () => _delete(file),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFF6B6B),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: AppUi.border(context)),
      ],
    );
  }
}
