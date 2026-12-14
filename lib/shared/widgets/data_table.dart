import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../layout/responsive.dart';
import 'states.dart';

/// A column definition: the label shown in the header plus the cell builder.
class TableColumnSpec<T> {
  const TableColumnSpec({
    required this.label,
    required this.cell,
    this.flex = 1,
    this.width,
    this.align = Alignment.centerLeft,
  });

  final String label;
  final Widget Function(BuildContext context, T row) cell;
  final int flex;
  final double? width;
  final Alignment align;
}

/// Data table that becomes a card list on phones.
///
/// The desktop layout matches the approved design: tinted header strip, 52px
/// rows, 1px dividers, right-aligned numeric columns.
class DataTableView<T> extends StatelessWidget {
  const DataTableView({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.emptyMessage = 'Nothing here yet',
    this.emptyAction,
    this.mobileTitle,
    this.mobileSubtitle,
    this.mobileTrailing,
    this.rowColor,
    this.header,
  });

  final List<TableColumnSpec<T>> columns;
  final List<T> rows;
  final void Function(T row)? onTap;
  final String emptyMessage;
  final Widget? emptyAction;
  final String Function(T row)? mobileTitle;
  final String Function(T row)? mobileSubtitle;
  final Widget Function(T row)? mobileTrailing;
  final Color? Function(T row)? rowColor;

  /// Optional widget shown above the header (filters, counts).
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (header != null) header!,
          EmptyState(message: emptyMessage, action: emptyAction, compact: true),
        ],
      );
    }
    return context.useCompactTables ? _mobile(context) : _desktop(context);
  }

  Widget _desktop(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (header != null) header!,
        Container(
          height: 38,
          decoration: BoxDecoration(
            color: palette.isDark ? palette.background : const Color(0xFFF7F9FC),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.sm),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: <Widget>[
              for (final TableColumnSpec<T> column in columns)
                _cellBox(
                  column,
                  Text(
                    column.label.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                  ),
                ),
            ],
          ),
        ),
        for (int i = 0; i < rows.length; i++)
          _DesktopRow<T>(
            row: rows[i],
            columns: columns,
            isLast: i == rows.length - 1,
            onTap: onTap == null ? null : () => onTap!(rows[i]),
            rowColor: rowColor?.call(rows[i]),
          ),
      ],
    );
  }

  Widget _cellBox(TableColumnSpec<T> column, Widget child) {
    final Widget aligned = Align(alignment: column.align, child: child);
    if (column.width != null) {
      return SizedBox(width: column.width, child: aligned);
    }
    return Expanded(flex: column.flex, child: aligned);
  }

  Widget _mobile(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (header != null) header!,
        for (final T row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Material(
              color: rowColor?.call(row) ?? palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: InkWell(
                onTap: onTap == null ? null : () => onTap!(row),
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              mobileTitle?.call(row) ??
                                  _firstCellText(context, row),
                              style: Theme.of(context).textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (mobileTrailing != null) mobileTrailing!(row),
                        ],
                      ),
                      if (mobileSubtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          mobileSubtitle!(row),
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          for (int i = 1; i < columns.length; i++)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  '${columns[i].label}: ',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontSize: 11.5),
                                ),
                                DefaultTextStyle.merge(
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: palette.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11.5,
                                      ),
                                  child: columns[i].cell(context, row),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _firstCellText(BuildContext context, T row) {
    // Best effort: the first column is almost always the record name. Feature
    // screens pass `mobileTitle` when they need something else.
    final Widget widget = columns.first.cell(context, row);
    if (widget is Text) return widget.data ?? '';
    return '';
  }
}

class _DesktopRow<T> extends StatelessWidget {
  const _DesktopRow({
    required this.row,
    required this.columns,
    required this.isLast,
    this.onTap,
    this.rowColor,
  });

  final T row;
  final List<TableColumnSpec<T>> columns;
  final bool isLast;
  final VoidCallback? onTap;
  final Color? rowColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget content = Container(
      constraints: const BoxConstraints(minHeight: AppSizes.tableRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
      decoration: BoxDecoration(
        color: rowColor,
        border: Border(
          bottom: BorderSide(
            color: isLast ? Colors.transparent : palette.divider,
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          for (final TableColumnSpec<T> column in columns)
            Builder(
              builder: (BuildContext context) {
                final Widget cell = DefaultTextStyle.merge(
                  style: Theme.of(context).textTheme.bodyMedium,
                  child: column.cell(context, row),
                );
                final Widget aligned = Align(alignment: column.align, child: cell);
                if (column.width != null) {
                  return SizedBox(width: column.width, child: aligned);
                }
                return Expanded(flex: column.flex, child: aligned);
              },
            ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}
