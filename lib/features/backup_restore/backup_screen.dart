import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/services/backup_service.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/page_header.dart';

/// Backup, restore and master-data export.
///
/// A backup is a ZIP with `manifest.json` (schema version, counts, SHA-256) and
/// a `VACUUM INTO` snapshot, so the file is portable between Windows and
/// Android and can be validated before it is ever restored.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  BackupInspection? _inspection;

  Future<void> _create() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).createBackupToFile();
      ref.invalidate(profileProvider);
      if (!mounted) return;
      showAppSnack(context, l10n.t('backup.created'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final BackupService service = ref.read(backupServiceProvider);
      final Uint8List? bytes = await service.pickBackupFile();
      if (bytes == null) return;
      final BackupInspection inspection = await service.inspect(bytes);
      if (!mounted) return;
      setState(() => _inspection = inspection);
      final bool ok = await _confirm(inspection);
      if (!ok) return;
      await service.restore(inspection);
      ref.read(databaseRevisionProvider.notifier).state++;
      ref.invalidate(profileProvider);
      if (!mounted) return;
      showAppSnack(context, l10n.t('backup.restored'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(BackupInspection inspection) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BackupManifest manifest = inspection.manifest;
    return showConfirmDialog(
      context,
          title: l10n.t('backup.restoreTitle'),
          message: <String>[
            '${l10n.t('backup.business')}: ${manifest.businessName.isEmpty ? '—' : manifest.businessName}',
            '${l10n.t('backup.createdAt')}: ${DateFormats.dateTime(manifest.createdAt)}',
            '${l10n.t('backup.schema')}: ${manifest.schemaVersion}',
            '${l10n.t('backup.checksum')}: OK',
            '',
            for (final MapEntry<String, int> entry in manifest.counts.entries)
              '${entry.key}: ${entry.value}',
            '',
            l10n.t('backup.safetyNote'),
          ].join('\n'),
      confirmLabel: l10n.t('backup.restore'),
      cancelLabel: l10n.t('common.cancel'),
      destructive: true,
    );
  }

  Future<void> _exportMaster(String kind) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final Uint8List bytes =
          await ref.read(backupServiceProvider).exportMasterData(kind);
      final String? path = await ref.read(exportServiceProvider).saveWithPicker(
            bytes: bytes,
            fileName: '$kind-${DateFormats.stamp(DateTime.now())}.csv',
            extensions: <String>['csv'],
          );
      if (mounted && path != null) showAppSnack(context, l10n.t('reports.exported'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final String? lastBackup = ref.watch(profileValueProvider).lastBackupAt == null
        ? null
        : DateFormats.dateTime(ref.watch(profileValueProvider).lastBackupAt!);

    return ListView(
      padding: context.pagePadding,
      children: <Widget>[
        PageHeader(
          title: l10n.t('backup.title'),
          subtitle: l10n.t('backup.subtitle'),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        ResponsiveGrid(
          minItemWidth: 280,
          children: <Widget>[
            ArvionCard(
              title: l10n.t('backup.createTitle'),
              subtitle: l10n.t('backup.createBody'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (lastBackup != null)
                    Text(
                      '${l10n.t('backup.lastBackup')}: $lastBackup',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _busy ? null : _create,
                    icon: const Icon(Icons.save_alt_rounded, size: 16),
                    label: Text(l10n.t('backup.create')),
                  ),
                ],
              ),
            ),
            ArvionCard(
              title: l10n.t('backup.restoreTitle'),
              subtitle: l10n.t('backup.restoreBody'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_inspection != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        '${_inspection!.manifest.businessName} · '
                        '${DateFormats.date(_inspection!.manifest.createdAt)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: Text(l10n.t('backup.restore')),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          title: l10n.t('backup.masterData'),
          subtitle: l10n.t('backup.masterDataBody'),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _exportMaster('products'),
                icon: const Icon(Icons.inventory_2_outlined, size: 16),
                label: Text(l10n.t('backup.exportProducts')),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _exportMaster('customers'),
                icon: const Icon(Icons.people_outline, size: 16),
                label: Text(l10n.t('backup.exportCustomers')),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          title: l10n.t('backup.whatIsInside'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final String line in <String>[
                l10n.t('backup.containsDb'),
                l10n.t('backup.containsManifest'),
                l10n.t('backup.containsSettings'),
                l10n.t('backup.containsPortable'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.check_rounded, size: 15, color: palette.success),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(line,
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}
