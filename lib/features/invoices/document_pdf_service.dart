import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../purchases/purchase.dart';
import '../reports/report_models.dart';
import '../sales/sale.dart';

/// Loaded once per process: PDF fonts are expensive to parse.
class _PdfFonts {
  _PdfFonts({
    required this.regular,
    required this.bold,
    required this.bengali,
    required this.bengaliBold,
  });

  final pw.Font regular;
  final pw.Font bold;
  final pw.Font bengali;
  final pw.Font bengaliBold;

  static _PdfFonts? _cache;

  static Future<_PdfFonts> load() async {
    if (_cache != null) return _cache!;
    Future<pw.Font> font(String path) async =>
        pw.Font.ttf(await rootBundle.load(path));
    _cache = _PdfFonts(
      regular: await font('assets/fonts/NotoSans-Regular.ttf'),
      bold: await font('assets/fonts/NotoSans-Bold.ttf'),
      bengali: await font('assets/fonts/NotoSansBengali-Regular.ttf'),
      bengaliBold: await font('assets/fonts/NotoSansBengali-Bold.ttf'),
    );
    return _cache!;
  }

  pw.ThemeData theme({required bool bangla}) => pw.ThemeData.withFont(
        base: bangla ? bengali : regular,
        bold: bangla ? bengaliBold : bold,
        fontFallback: <pw.Font>[bengali, regular],
      );
}

/// Builds printable documents: sales invoices, purchase bills, statements and
/// reports. Layout follows the approved document style: brand header, tinted
/// table header, right-aligned amounts, footer with page numbers.
class DocumentPdfService {
  static const PdfColor _accent = PdfColor.fromInt(0xFF007BFF);
  static const PdfColor _ink = PdfColor.fromInt(0xFF16233F);
  static const PdfColor _muted = PdfColor.fromInt(0xFF5C6B85);
  static const PdfColor _line = PdfColor.fromInt(0xFFE4E9F2);
  static const PdfColor _headerFill = PdfColor.fromInt(0xFFF7F9FC);

  static Future<pw.MemoryImage?> _logo() async {
    try {
      final ByteData data =
          await rootBundle.load('assets/branding/shared/symbol_light.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static String _amount(int minor, BusinessProfile profile) =>
      MoneyFormat.format(
        minor,
        symbol: profile.currencySymbol,
        decimals: profile.currencyDecimals,
      );

  // ---------------------------------------------------------------------------
  // Sales invoice
  // ---------------------------------------------------------------------------
  static Future<Uint8List> saleInvoice({
    required Sale sale,
    required BusinessProfile profile,
  }) async {
    final bool bangla = profile.isBangla;
    final _PdfFonts fonts = await _PdfFonts.load();
    final AppLocalizations l10n = AppLocalizations(profile.locale);
    final pw.Document doc = pw.Document(
      title: sale.invoiceNo,
      author: profile.displayName,
    );
    final pw.MemoryImage? logo = await _logo();

    final List<pw.Widget> header = <pw.Widget>[
      _brandHeader(
        profile: profile,
        logo: logo,
        documentTitle: l10n.t('doc.invoice'),
        reference: sale.invoiceNo,
        dateLine:
            '${l10n.t('doc.invoiceDate')}: ${DateFormats.date(sale.date, months: l10n.shortMonths)}',
        status: sale.status,
      ),
      pw.SizedBox(height: 14),
      _partyBlock(
        l10n.t('doc.billTo'),
        sale.customerName ?? l10n.t('sales.walkIn'),
      ),
      pw.SizedBox(height: 12),
    ];

    const int rowsPerPage = 14;
    final List<List<SaleItem>> chunks = _chunk(sale.items, rowsPerPage);
    final List<List<SaleItem>> pages =
        chunks.isEmpty ? <List<SaleItem>>[<SaleItem>[]] : chunks;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: fonts.theme(bangla: bangla),
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
        footer: (pw.Context context) => _footer(context, l10n, profile),
        build: (pw.Context context) => <pw.Widget>[
          ...header,
          _salesTable(pages.first, sale: sale, profile: profile, l10n: l10n),
          if (pages.length == 1) ...<pw.Widget>[
            pw.SizedBox(height: 8),
            _totalsBlock(sale: sale, profile: profile, l10n: l10n),
            pw.SizedBox(height: 18),
            _signatures(l10n),
            pw.SizedBox(height: 12),
            _terms(profile, l10n),
          ],
        ],
      ),
    );

    // Additional pages: repeat the table header, totals only on the last page.
    for (int i = 1; i < pages.length; i++) {
      final bool isLast = i == pages.length - 1;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: fonts.theme(bangla: bangla),
          margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
          footer: (pw.Context context) => _footer(context, l10n, profile),
          build: (pw.Context context) => <pw.Widget>[
            _continuedHeader(profile, sale.invoiceNo, l10n),
            pw.SizedBox(height: 10),
            _salesTable(pages[i], sale: sale, profile: profile, l10n: l10n),
            if (isLast) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              _totalsBlock(sale: sale, profile: profile, l10n: l10n),
              pw.SizedBox(height: 18),
              _signatures(l10n),
            ],
          ],
        ),
      );
    }

    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Purchase bill
  // ---------------------------------------------------------------------------
  static Future<Uint8List> purchaseBill({
    required Purchase purchase,
    required BusinessProfile profile,
  }) async {
    final bool bangla = profile.isBangla;
    final _PdfFonts fonts = await _PdfFonts.load();
    final AppLocalizations l10n = AppLocalizations(profile.locale);
    final pw.Document doc = pw.Document(title: purchase.billNo);
    final pw.MemoryImage? logo = await _logo();
    final List<List<PurchaseItem>> chunks =
        _chunk(purchase.items, 16);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: fonts.theme(bangla: bangla),
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
        footer: (pw.Context context) => _footer(context, l10n, profile),
        build: (pw.Context context) => <pw.Widget>[
          _brandHeader(
            profile: profile,
            logo: logo,
            documentTitle: l10n.t('doc.bill'),
            reference: purchase.billNo,
            dateLine:
                '${l10n.t('doc.invoiceDate')}: ${DateFormats.date(purchase.date, months: l10n.shortMonths)}',
            status: purchase.status,
          ),
          pw.SizedBox(height: 14),
          _partyBlock(l10n.t('purchases.supplier'),
              purchase.supplierName ?? '—'),
          pw.SizedBox(height: 12),
          _purchaseTable(
            chunks.isEmpty ? <PurchaseItem>[] : chunks.first,
            profile: profile,
            l10n: l10n,
          ),
          if (chunks.length <= 1) ...<pw.Widget>[
            pw.SizedBox(height: 8),
            _purchaseTotals(purchase, profile, l10n),
          ],
        ],
      ),
    );

    for (int i = 1; i < chunks.length; i++) {
      final bool isLast = i == chunks.length - 1;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: fonts.theme(bangla: bangla),
          margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
          footer: (pw.Context context) => _footer(context, l10n, profile),
          build: (pw.Context context) => <pw.Widget>[
            _continuedHeader(profile, purchase.billNo, l10n),
            pw.SizedBox(height: 10),
            _purchaseTable(chunks[i], profile: profile, l10n: l10n),
            if (isLast) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              _purchaseTotals(purchase, profile, l10n),
            ],
          ],
        ),
      );
    }
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Statements and reports
  // ---------------------------------------------------------------------------
  static Future<Uint8List> statement({
    required BusinessProfile profile,
    required String partyName,
    required String title,
    required List<dynamic> entries,
    required int closingBalanceMinor,
  }) async {
    final bool bangla = profile.isBangla;
    final _PdfFonts fonts = await _PdfFonts.load();
    final AppLocalizations l10n = AppLocalizations(profile.locale);
    final pw.Document doc = pw.Document(title: title);
    final pw.MemoryImage? logo = await _logo();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: fonts.theme(bangla: bangla),
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
        footer: (pw.Context context) => _footer(context, l10n, profile),
        build: (pw.Context context) {
          int running = 0;
          final List<List<String>> rows = <List<String>>[];
          for (final dynamic entry in entries) {
            final int debit = (entry.debitMinor as int?) ?? 0;
            final int credit = (entry.creditMinor as int?) ?? 0;
            running += debit - credit;
            rows.add(<String>[
              DateFormats.date(entry.date as DateTime, months: l10n.shortMonths),
              entry.description as String,
              debit == 0 ? '' : MoneyFormat.plain(debit, decimals: profile.currencyDecimals, grouping: false),
              credit == 0 ? '' : MoneyFormat.plain(credit, decimals: profile.currencyDecimals, grouping: false),
              MoneyFormat.plain(running, decimals: profile.currencyDecimals, grouping: false),
            ]);
          }
          return <pw.Widget>[
            _brandHeader(
              profile: profile,
              logo: logo,
              documentTitle: title,
              reference: partyName,
              dateLine: DateFormats.date(DateTime.now(), months: l10n.shortMonths),
              status: null,
            ),
            pw.SizedBox(height: 14),
            _table(
              headers: <String>[
                l10n.t('common.date'),
                l10n.t('doc.description'),
                'Debit',
                'Credit',
                l10n.t('common.balance'),
              ],
              rows: rows,
              rightAligned: const <int>{2, 3, 4},
            ),
            pw.SizedBox(height: 10),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                '${l10n.t('common.balance')}: '
                '${_amount(closingBalanceMinor, profile)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
              ),
            ),
          ];
        },
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> report({
    required ReportTable table,
    required BusinessProfile profile,
  }) async {
    final bool bangla = profile.isBangla;
    final _PdfFonts fonts = await _PdfFonts.load();
    final AppLocalizations l10n = AppLocalizations(profile.locale);
    final pw.Document doc = pw.Document(title: table.title);
    final pw.MemoryImage? logo = await _logo();

    const int rowsPerPage = 24;
    final List<List<List<String>>> pages = _chunk(table.rows, rowsPerPage);
    final List<List<List<String>>> pageList =
        pages.isEmpty ? <List<List<String>>>[<List<String>>[]] : pages;

    for (int i = 0; i < pageList.length; i++) {
      final bool isLast = i == pageList.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: fonts.theme(bangla: bangla),
          margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 32),
          build: (pw.Context context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: <pw.Widget>[
              _brandHeader(
                profile: profile,
                logo: logo,
                documentTitle: table.title,
                reference: table.periodLabel,
                dateLine: DateFormats.date(DateTime.now(), months: l10n.shortMonths),
                status: null,
              ),
              pw.SizedBox(height: 12),
              _table(
                headers: table.columns,
                rows: pageList[i],
                rightAligned: <int>{
                  for (int c = 0; c < table.columns.length; c++)
                    if (_looksNumeric(table, c)) c,
                },
              ),
              pw.Spacer(),
              if (isLast && table.summary.isNotEmpty) ...<pw.Widget>[
                pw.Divider(color: _line),
                for (final ReportSummary item in table.summary)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: <pw.Widget>[
                        pw.Text(item.label,
                            style: const pw.TextStyle(fontSize: 9.5, color: _muted)),
                        pw.Text(
                          item.value,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: item.emphasize
                                ? pw.FontWeight.bold
                                : pw.FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              pw.SizedBox(height: 8),
              _footerLine(context, l10n, profile),
            ],
          ),
        ),
      );
    }
    return doc.save();
  }

  static bool _looksNumeric(ReportTable table, int column) {
    if (table.rows.isEmpty) return false;
    int numeric = 0;
    for (final List<String> row in table.rows.take(6)) {
      if (column < row.length && double.tryParse(row[column]) != null) numeric++;
    }
    return numeric >= (table.rows.take(6).length ~/ 2).clamp(1, 6);
  }

  // ---------------------------------------------------------------------------
  // Shared building blocks
  // ---------------------------------------------------------------------------
  static List<List<T>> _chunk<T>(List<T> items, int size) {
    final List<List<T>> result = <List<T>>[];
    for (int i = 0; i < items.length; i += size) {
      result.add(items.sublist(i, i + size > items.length ? items.length : i + size));
    }
    return result;
  }

  static pw.Widget _brandHeader({
    required BusinessProfile profile,
    required pw.MemoryImage? logo,
    required String documentTitle,
    String? reference,
    String? dateLine,
    String? status,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        if (logo != null)
          pw.SizedBox(
            width: 38,
            height: 38,
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          ),
        if (logo != null) pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                profile.displayName.isEmpty ? 'ARVION' : profile.displayName,
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
              if (profile.address.isNotEmpty)
                pw.Text(profile.address,
                    style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
              if (profile.phone.isNotEmpty || profile.email.isNotEmpty)
                pw.Text(
                  <String>[
                    if (profile.phone.isNotEmpty) profile.phone,
                    if (profile.email.isNotEmpty) profile.email,
                  ].join(' · '),
                  style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                ),
              if (profile.taxId.isNotEmpty)
                pw.Text('VAT/Tax: ${profile.taxId}',
                    style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: <pw.Widget>[
            pw.Text(
              documentTitle.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: _accent,
              ),
            ),
            if (reference != null && reference.isNotEmpty)
              pw.Text(reference,
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            if (dateLine != null)
              pw.Text(dateLine,
                  style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
            if (status != null)
              pw.Text(status.toUpperCase(),
                  style: const pw.TextStyle(fontSize: 8, color: _muted)),
          ],
        ),
      ],
    );
  }

  static pw.Widget _continuedHeader(
    BusinessProfile profile,
    String reference,
    AppLocalizations l10n,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Text(
          '${profile.displayName} · $reference',
          style: const pw.TextStyle(fontSize: 9, color: _muted),
        ),
        pw.Divider(color: _line),
      ],
    );
  }

  static pw.Widget _partyBlock(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _line),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(label,
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
          pw.SizedBox(height: 2),
          pw.Text(value,
              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static pw.Widget _salesTable(
    List<SaleItem> items, {
    required Sale sale,
    required BusinessProfile profile,
    required AppLocalizations l10n,
  }) {
    return _table(
      headers: <String>[
        l10n.t('doc.description'),
        l10n.t('doc.qty'),
        l10n.t('doc.rate'),
        l10n.t('doc.lineTotal'),
      ],
      rows: items
          .map(
            (SaleItem item) => <String>[
              item.description,
              item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2),
              MoneyFormat.plain(item.unitPriceMinor,
                  decimals: profile.currencyDecimals, grouping: false),
              MoneyFormat.plain(item.lineTotalMinor,
                  decimals: profile.currencyDecimals, grouping: false),
            ],
          )
          .toList(growable: false),
      rightAligned: const <int>{1, 2, 3},
    );
  }

  static pw.Widget _purchaseTable(
    List<PurchaseItem> items, {
    required BusinessProfile profile,
    required AppLocalizations l10n,
  }) {
    return _table(
      headers: <String>[
        l10n.t('doc.description'),
        l10n.t('doc.qty'),
        l10n.t('doc.rate'),
        l10n.t('doc.lineTotal'),
      ],
      rows: items
          .map(
            (PurchaseItem item) => <String>[
              item.description,
              item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2),
              MoneyFormat.plain(item.unitPriceMinor,
                  decimals: profile.currencyDecimals, grouping: false),
              MoneyFormat.plain(item.lineTotalMinor,
                  decimals: profile.currencyDecimals, grouping: false),
            ],
          )
          .toList(growable: false),
      rightAligned: const <int>{1, 2, 3},
    );
  }

  static pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
    Set<int> rightAligned = const <int>{},
  }) {
    return pw.Table(
      border: pw.TableBorder.symmetric(
        inside: const pw.BorderSide(color: _line, width: 0.6),
      ),
      columnWidths: <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(3.4),
        for (int i = 1; i < headers.length; i++)
          i: const pw.FlexColumnWidth(1.4),
      },
      children: <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _headerFill),
          children: headers
              .asMap()
              .entries
              .map(
                (MapEntry<int, String> entry) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                  child: pw.Text(
                    entry.value.toUpperCase(),
                    textAlign: rightAligned.contains(entry.key)
                        ? pw.TextAlign.right
                        : pw.TextAlign.left,
                    style: pw.TextStyle(
                      fontSize: 7.6,
                      fontWeight: pw.FontWeight.bold,
                      color: _muted,
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        ),
        for (final List<String> row in rows)
          pw.TableRow(
            children: row
                .asMap()
                .entries
                .map(
                  (MapEntry<int, String> entry) => pw.Padding(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    child: pw.Text(
                      entry.value,
                      textAlign: rightAligned.contains(entry.key)
                          ? pw.TextAlign.right
                          : pw.TextAlign.left,
                      style: const pw.TextStyle(fontSize: 8.6),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
      ],
    );
  }

  static pw.Widget _totalsBlock({
    required Sale sale,
    required BusinessProfile profile,
    required AppLocalizations l10n,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: <pw.Widget>[
        pw.Container(
          width: 210,
          child: pw.Column(
            children: <pw.Widget>[
              _totalRow(l10n.t('common.subtotal'), _amount(sale.subtotalMinor, profile)),
              if (sale.discountMinor != 0)
                _totalRow(l10n.t('common.discount'),
                    '- ${_amount(sale.discountMinor, profile)}'),
              if (sale.taxMinor != 0)
                _totalRow(l10n.t('common.tax'), _amount(sale.taxMinor, profile)),
              pw.Divider(color: _line, height: 8),
              _totalRow(l10n.t('common.total'), _amount(sale.totalMinor, profile),
                  bold: true),
              _totalRow(l10n.t('doc.paidAmount'), _amount(sale.paidMinor, profile)),
              _totalRow(l10n.t('doc.dueAmount'), _amount(sale.dueMinor, profile),
                  bold: true, color: _accent),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _purchaseTotals(
    Purchase purchase,
    BusinessProfile profile,
    AppLocalizations l10n,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: <pw.Widget>[
        pw.Container(
          width: 210,
          child: pw.Column(
            children: <pw.Widget>[
              _totalRow(l10n.t('common.subtotal'), _amount(purchase.subtotalMinor, profile)),
              if (purchase.discountMinor != 0)
                _totalRow(l10n.t('common.discount'),
                    '- ${_amount(purchase.discountMinor, profile)}'),
              if (purchase.taxMinor != 0)
                _totalRow(l10n.t('common.tax'), _amount(purchase.taxMinor, profile)),
              pw.Divider(color: _line, height: 8),
              _totalRow(l10n.t('common.total'),
                  _amount(purchase.totalMinor, profile), bold: true),
              _totalRow(l10n.t('doc.paidAmount'),
                  _amount(purchase.paidMinor, profile)),
              _totalRow(l10n.t('doc.dueAmount'),
                  _amount(purchase.dueMinor, profile), bold: true, color: _accent),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _totalRow(String label, String value,
      {bool bold = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(label,
              style: pw.TextStyle(
                fontSize: 9,
                color: color ?? _muted,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              )),
          pw.Text(value,
              style: pw.TextStyle(
                fontSize: bold ? 10 : 9,
                color: color ?? _ink,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              )),
        ],
      ),
    );
  }

  static pw.Widget _signatures(AppLocalizations l10n) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        for (final String label in <String>[
          l10n.t('doc.receivedBy'),
          l10n.t('doc.authorizedSignature'),
        ])
          pw.Column(
            children: <pw.Widget>[
              pw.Container(width: 130, height: 26),
              pw.Container(
                width: 130,
                height: 0.7,
                color: _line,
              ),
              pw.SizedBox(height: 3),
              pw.Text(label,
                  style: const pw.TextStyle(fontSize: 8, color: _muted)),
            ],
          ),
      ],
    );
  }

  static pw.Widget _terms(BusinessProfile profile, AppLocalizations l10n) {
    if (profile.invoiceTerms.isEmpty && profile.invoiceFooter.isEmpty) {
      return pw.SizedBox.shrink();
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        if (profile.invoiceTerms.isNotEmpty)
          pw.Text(profile.invoiceTerms,
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
        if (profile.invoiceFooter.isNotEmpty)
          pw.Text(profile.invoiceFooter,
              style: const pw.TextStyle(fontSize: 8, color: _muted)),
      ],
    );
  }

  static pw.Widget _footer(
    pw.Context context,
    AppLocalizations l10n,
    BusinessProfile profile,
  ) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: <pw.Widget>[
        pw.Divider(color: _line, height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              l10n.t('doc.thankYou'),
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
            pw.Text(
              l10n.t('doc.page', args: <String, String>{
                'page': '${context.pageNumber}',
                'total': '${context.pagesCount}',
              }),
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _footerLine(
    pw.Context context,
    AppLocalizations l10n,
    BusinessProfile profile,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(l10n.t('doc.generatedBy'),
            style: const pw.TextStyle(fontSize: 7.5, color: _muted)),
        pw.Text(
          l10n.t('doc.page', args: <String, String>{
            'page': '${context.pageNumber}',
            'total': '${context.pagesCount}',
          }),
          style: const pw.TextStyle(fontSize: 7.5, color: _muted),
        ),
      ],
    );
  }
}
