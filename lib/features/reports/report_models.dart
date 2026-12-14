import 'package:flutter/foundation.dart';

@immutable
class ReportSummary {
  const ReportSummary({required this.label, required this.value, this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;
}

/// A printable/exportable report: a title, a header row, body rows and a
/// summary block. The same object feeds the PDF, CSV and XLSX exporters, so what
/// you see on screen is exactly what is exported.
@immutable
class ReportTable {
  const ReportTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.summary = const <ReportSummary>[],
    this.periodLabel = '',
  });

  final String title;
  final List<String> columns;
  final List<List<String>> rows;
  final List<ReportSummary> summary;
  final String periodLabel;

  bool get isEmpty => rows.isEmpty;

  static const ReportTable empty = ReportTable(
    title: 'Report',
    columns: <String>[],
    rows: <List<String>>[],
  );
}
