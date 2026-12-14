import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Printing/preview entry point for generated PDFs.
///
/// `Printing.layoutPdf` shows the system print dialog on Windows and the print
/// sheet on Android; both also offer "save as PDF". If the platform cannot print,
/// callers fall back to the export file picker.
abstract final class DocumentActions {
  static Future<bool> printPdf({
    required Uint8List bytes,
    required String name,
  }) async {
    try {
      await Printing.layoutPdf(
        name: name,
        onLayout: (PdfPageFormat format) async => bytes,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Renders a raster preview of the first page (used by the invoice screen).
  static Future<void> previewFirstPage({
    required Uint8List bytes,
    required String name,
  }) async {
    await Printing.layoutPdf(
      name: name,
      onLayout: (PdfPageFormat format) async => bytes,
    );
  }
}
