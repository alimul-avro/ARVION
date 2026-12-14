import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../features/invoices/document_pdf_service.dart';
import '../../features/reports/report_models.dart';
import '../errors/app_exception.dart';
import '../models/business_profile.dart';
import '../utils/formatters.dart';

enum ExportFormat { pdf, csv, xlsx }

/// Turns [ReportTable] data into files the user can keep.
///
/// Exported rows are exactly the filtered/sorted rows shown on screen: the
/// screen and the exporter both receive the same [ReportTable] instance.
class ExportService {
  const ExportService();

  String suggestedFileName(String title, ExportFormat format) {
    final String slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final String extension = switch (format) {
      ExportFormat.pdf => 'pdf',
      ExportFormat.csv => 'csv',
      ExportFormat.xlsx => 'xlsx',
    };
    return '$slug-${DateFormats.stamp(DateTime.now())}.$extension';
  }

  Future<Uint8List> build(
    ReportTable table, {
    required ExportFormat format,
    required BusinessProfile profile,
  }) async {
    switch (format) {
      case ExportFormat.pdf:
        return DocumentPdfService.report(table: table, profile: profile);
      case ExportFormat.csv:
        return utf8.encode(toCsv(table));
      case ExportFormat.xlsx:
        return _xlsx(table);
    }
  }

  /// CSV body: a title line, the period, a blank line, then header + rows.
  String toCsv(ReportTable table) {
    final List<List<String>> rows = <List<String>>[
      <String>[table.title],
      if (table.periodLabel.isNotEmpty) <String>[table.periodLabel],
      <String>[],
      table.columns,
      ...table.rows,
      <String>[],
      for (final ReportSummary item in table.summary)
        <String>[item.label, item.value],
    ];
    return const ListToCsvConverter(eol: '\r\n').convert(rows);
  }

  Uint8List _xlsx(ReportTable table) {
    try {
      final Excel excel = Excel.createExcel();
      final String sheetName = table.title.length > 30
          ? table.title.substring(0, 30)
          : table.title;
      final Sheet sheet = excel[sheetName];
      // The default sheet created by Excel.createExcel() is "Sheet1".
      if (sheetName != 'Sheet1') {
        excel.delete('Sheet1');
      }
      sheet.appendRow(<CellValue>[TextCellValue(table.title)]);
      if (table.periodLabel.isNotEmpty) {
        sheet.appendRow(<CellValue>[TextCellValue(table.periodLabel)]);
      }
      sheet.appendRow(<CellValue>[]);
      sheet.appendRow(
        table.columns.map<CellValue>((String c) => TextCellValue(c)).toList(),
      );
      for (final List<String> row in table.rows) {
        sheet.appendRow(
          row
              .map<CellValue>(
                (String cell) => double.tryParse(cell) == null
                    ? TextCellValue(cell)
                    : DoubleCellValue(double.parse(cell)),
              )
              .toList(),
        );
      }
      for (final ReportSummary item in table.summary) {
        sheet.appendRow(<CellValue>[
          TextCellValue(item.label),
          TextCellValue(item.value),
        ]);
      }
      final List<int>? bytes = excel.save();
      if (bytes == null) throw const AppException(ErrorCodes.database);
      return Uint8List.fromList(bytes);
    } catch (error) {
      throw AppException(ErrorCodes.database, details: '$error');
    }
  }

  /// Saves [bytes] through the platform file dialog.
  ///
  /// Desktop returns a path and this method writes the file; on Android the
  /// picker writes the bytes itself, so nothing is written twice.
  Future<String?> saveWithPicker({
    required Uint8List bytes,
    required String fileName,
    required List<String> extensions,
  }) async {
    final String? path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save ${p.basename(fileName)}',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: extensions,
      bytes: bytes,
    );
    if (path == null) return null;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      await File(path).writeAsBytes(bytes, flush: true);
    }
    return path;
  }

  /// Reads a CSV/XLSX file chosen by the user and returns its rows as text.
  Future<List<List<String>>?> pickTabularFile() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['csv', 'xlsx'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final PlatformFile file = result.files.first;
    final Uint8List? bytes = file.bytes ??
        (file.path == null ? null : await File(file.path!).readAsBytes());
    if (bytes == null) return null;
    final String extension = (file.extension ?? '').toLowerCase();
    if (extension == 'xlsx') {
      final Excel excel = Excel.decodeBytes(bytes);
      final String first = excel.tables.keys.first;
      final Sheet sheet = excel.tables[first]!;
      return sheet.rows
          .map(
            (List<Data?> row) => row
                .map((Data? cell) => cell?.value?.toString().trim() ?? '')
                .toList(growable: false),
          )
          .where((List<String> row) => row.any((String c) => c.isNotEmpty))
          .toList(growable: false);
    }
    final String text = utf8.decode(bytes, allowMalformed: true);
    final List<List<dynamic>> decoded = const CsvToListConverter(
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(text);
    return decoded
        .map(
          (List<dynamic> row) =>
              row.map((dynamic cell) => cell.toString().trim()).toList(growable: false),
        )
        .where((List<String> row) => row.any((String c) => c.isNotEmpty))
        .toList(growable: false);
  }
}
