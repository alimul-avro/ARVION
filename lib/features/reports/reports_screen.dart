import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/services/document_actions.dart';
import '../../core/services/export_service.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import 'report_models.dart';

enum ReportKind {
  sales,
  purchases,
  expenses,
  profit,
  dues,
  inventory,
  payments,
  cashFlow,
  productPerformance,
}

/// Report studio: pick a report, a period, then view/print/export exactly the
/// rows on screen (the same [ReportTable] feeds every exporter).
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportKind _kind = ReportKind.sales;
  late DateTime _from;
  late DateTime _to;
  Future<ReportTable>? _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    _from = DateTime(now.year, now.month, 1);
    _to = now;
    _run();
  }

  Future<ReportTable> _build() {
    final repo = ref.read(reportsRepositoryProvider);
    final AppLocalizations l10n = AppLocalizations.of(context);
    String fmt(DateTime date) => DateFormats.date(date, months: l10n.shortMonths);
    switch (_kind) {
      case ReportKind.sales:
        return repo.sales(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.purchases:
        return repo.purchases(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.expenses:
        return repo.expenses(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.profit:
        return repo.profit(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.dues:
        return repo.dues(dateFormat: fmt);
      case ReportKind.inventory:
        return repo.inventory();
      case ReportKind.payments:
        return repo.payments(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.cashFlow:
        return repo.cashFlow(from: _from, to: _to, dateFormat: fmt);
      case ReportKind.productPerformance:
        return repo.productPerformance(from: _from, to: _to, dateFormat: fmt);
    }
  }

  void _run() {
    setState(() => _future = _build());
  }

  Future<void> _export(ReportTable table, ExportFormat format) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.read(profileValueProvider);
    setState(() => _busy = true);
    try {
      final ExportService service = ref.read(exportServiceProvider);
      final Uint8List bytes =
          await service.build(table, format: format, profile: profile);
      final String name = service.suggestedFileName(table.title, format);
      final String? path = await service.saveWithPicker(
        bytes: bytes,
        fileName: name,
        extensions: <String>[
          switch (format) {
            ExportFormat.pdf => 'pdf',
            ExportFormat.csv => 'csv',
            ExportFormat.xlsx => 'xlsx',
          },
        ],
      );
      if (!mounted) return;
      if (path != null) showAppSnack(context, l10n.t('reports.exported'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print(ReportTable table) async {
    final BusinessProfile profile = ref.read(profileValueProvider);
    try {
      final Uint8List bytes = await ref
          .read(exportServiceProvider)
          .build(table, format: ExportFormat.pdf, profile: profile);
      await DocumentActions.printPdf(bytes: bytes, name: table.title);
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    }
  }

  void _preset(String preset) {
    final DateTime now = DateTime.now();
    setState(() {
      switch (preset) {
        case 'month':
          _from = DateTime(now.year, now.month, 1);
          _to = now;
        case 'last30':
          _from = now.subtract(const Duration(days: 30));
          _to = now;
        case 'year':
          _from = DateTime(now.year, 1, 1);
          _to = now;
      }
    });
    _run();
  }

  @override
  Widget build(BuildContext context) {
    ref.reloadAfterSync(_build, (loaded) => setState(() => _future = loaded));
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final BusinessProfile profile = ref.watch(profileValueProvider);

    return FutureBuilder<ReportTable>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<ReportTable> snapshot) {
        final ReportTable? table = snapshot.data;
        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: l10n.t('reports.title'),
              subtitle: l10n.t('reports.subtitle'),
              actions: <Widget>[
                if (table != null) ...<Widget>[
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _print(table),
                    icon: const Icon(Icons.print_rounded, size: 16),
                    label: Text(l10n.t('common.print')),
                  ),
                  PopupMenuButton<ExportFormat>(
                    enabled: !_busy,
                    onSelected: (ExportFormat format) => _export(table, format),
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<ExportFormat>>[
                      PopupMenuItem<ExportFormat>(
                        value: ExportFormat.pdf,
                        child: Text(l10n.t('reports.exportPdf')),
                      ),
                      PopupMenuItem<ExportFormat>(
                        value: ExportFormat.csv,
                        child: Text(l10n.t('reports.exportCsv')),
                      ),
                      PopupMenuItem<ExportFormat>(
                        value: ExportFormat.xlsx,
                        child: Text(l10n.t('reports.exportXlsx')),
                      ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.download_rounded,
                              size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            l10n.t('common.export'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ArvionCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: <Widget>[
                  SizedBox(
                    width: 260,
                    child: AppDropdown<ReportKind>(
                      label: l10n.t('reports.report'),
                      value: _kind,
                      items: <DropdownMenuItem<ReportKind>>[
                        for (final ReportKind kind in ReportKind.values)
                          DropdownMenuItem<ReportKind>(
                            value: kind,
                            child: Text(l10n.t('reports.${kind.name}')),
                          ),
                      ],
                      onChanged: (ReportKind? value) {
                        if (value == null) return;
                        setState(() => _kind = value);
                        _run();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: AppDateField(
                      label: l10n.t('common.from'),
                      value: _from,
                      months: l10n.shortMonths,
                      onChanged: (DateTime value) {
                        setState(() => _from = value);
                        _run();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: AppDateField(
                      label: l10n.t('common.to'),
                      value: _to,
                      months: l10n.shortMonths,
                      onChanged: (DateTime value) {
                        setState(() => _to = value);
                        _run();
                      },
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => _preset('month'),
                    child: Text(l10n.t('common.thisMonth')),
                  ),
                  OutlinedButton(
                    onPressed: () => _preset('last30'),
                    child: Text(l10n.t('common.last30')),
                  ),
                  OutlinedButton(
                    onPressed: () => _preset('year'),
                    child: Text(l10n.t('common.thisYear')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (snapshot.connectionState == ConnectionState.waiting ||
                snapshot.data == null && !snapshot.hasError)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: LoadingState(),
              )
            else if (snapshot.hasError)
              ErrorState(
                message: l10n.t('errors.database'),
                onRetry: _run,
                retryLabel: l10n.t('app.retry'),
              )
            else
              ArvionCard(
                title: table!.title,
                subtitle: table.periodLabel,
                child: table.isEmpty
                    ? EmptyState(message: l10n.t('reports.empty'))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowHeight: 40,
                              dataRowMinHeight: 36,
                              dataRowMaxHeight: 44,
                              columnSpacing: AppSpacing.xl,
                              headingTextStyle: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: palette.textSecondary,
                                  ),
                              dataTextStyle: Theme.of(context).textTheme.bodySmall,
                              columns: <DataColumn>[
                                for (final String column in table.columns)
                                  DataColumn(label: Text(column.toUpperCase())),
                              ],
                              rows: <DataRow>[
                                for (final List<String> row in table.rows)
                                  DataRow(
                                    cells: <DataCell>[
                                      for (final String cell in row)
                                        DataCell(Text(cell)),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          if (table.summary.isNotEmpty) ...<Widget>[
                            Divider(color: palette.divider, height: AppSpacing.xl),
                            Wrap(
                              spacing: AppSpacing.xl,
                              runSpacing: AppSpacing.md,
                              children: <Widget>[
                                for (final ReportSummary item in table.summary)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.label,
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                      Text(
                                        '${profile.currencySymbol} ${item.value}',
                                        style: (item.emphasize
                                                ? Theme.of(context).textTheme.titleMedium
                                                : Theme.of(context).textTheme.bodyMedium)
                                            ?.copyWith(
                                          fontWeight:
                                              item.emphasize ? FontWeight.w700 : null,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        );
      },
    );
  }
}
