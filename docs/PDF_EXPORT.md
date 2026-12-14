# ARVION — PDF and Export

## 1. Documents

| Document | Builder | Contents |
|---|---|---|
| Sales invoice | `DocumentPdfService.saleInvoice` | brand header, invoice number/date/status, bill-to, item table, totals (subtotal, discount, tax, total, paid, due), note, footer, page numbers |
| Purchase bill | `DocumentPdfService.purchaseBill` | same layout with supplier and bill number |
| Customer statement | `DocumentPdfService.statement` (party detail screen) | opening, documents, payments, running balance |
| Supplier statement | same | same with payables |
| Reports | `DocumentPdfService.report` | title, period, repeating table header, summary block, page x of y |

All of them are A4, 32 pt margins, with a footer line and the light-mode symbol.
Currency uses the profile's symbol and decimals; dates use the active language's
short month names.

## 2. Multi-page behaviour

The invoice splits items into pages of 14 rows and each page repeats the document
header and the table header. Reports use a `MultiPage` with
`repeat: true` on the header and a page-number footer, so headers repeat on every
page and long descriptions wrap inside their cell.

## 3. Fonts

| Language | Font |
|---|---|
| English | `assets/fonts/NotoSans-Regular.ttf`, `-SemiBold`, `-Bold` |
| Bangla | `assets/fonts/NotoSansBengali-Regular.ttf`, `-Bold` |

They are loaded with `rootBundle.load` inside `_PdfFonts.load()` and registered
with `pw.Font.ttf`, so the PDF is fully embedded and does not depend on a system
font. Both are OFL-1.1 and are shipped with the app.

## 4. Export formats

`ExportService.build(ReportTable, format, profile)`:

| Format | Implementation |
|---|---|
| PDF | `DocumentPdfService.report` |
| CSV | `ListToCsvConverter(eol: \r\n)` — title, period, header, rows, summary |
| XLSX | `excel` package: title, period, header, rows (numeric cells detected), summary |

The `ReportTable` passed to the exporter is the same object rendered on screen,
so an export always matches the visible filter/period — there is no second query.

Saving uses `FilePicker.platform.saveFile`; desktop writes the bytes after the
dialog, Android lets the picker write them. A cancelled dialog is not an error.

## 5. Bengali validation — INSPECTED (OpenType shaping limitation confirmed)

Visual inspection of a rendered Bengali invoice (`INV-00001`, Bangla customer
name `"করিম মিয়া"`, Bangla item `"মিনিকেট চাল ২৫ কেজি"`, Bangla labels and
totals) was completed on the main Windows PC during Stage 4:

* **What works:** The A4 layout, ARVION symbol header (`symbol_light.png`),
  table structure, borders, currency symbol `৳`, totals, signature lines, and
  page numbers render cleanly. `NotoSansBengali-Regular.ttf` and `-Bold.ttf`
  embed cleanly with zero missing-glyph boxes.
* **Confirmed limitation:** As anticipated, Dart's `pdf` package draws glyphs
  in logical Unicode order without a full OpenType (HarfBuzz) shaping engine:
  * Pre-base vowel signs (`ি`, `ে`) render after the consonant instead of
    reordering before it (e.g., `করিম মিয়া`, `মিনিকেট`, `কেজি`).
  * Split vowel signs (`ো`) display a detached/dotted-circle glyph (`মোট`,
    `রোড`, `পরিশোধিত`).
  * Conjuncts (`ট্রেডিং`, `প্রাপক`, `স্বাক্ষর`, `গ্রহণকারী`) render with
    visible hasanta (`্`) rather than ligated conjunct forms.
* **Recommended next-stage options (not a font swap):**
  1. Render Bangla text segments via Flutter's native HarfBuzz text painter
     (`ParagraphBuilder` → rasterized high-DPI image) before placing in PDF, or
  2. Introduce a shaping-capable PDF generation pipeline / pre-shaper.

**Note:** In-app Bangla UI text (Windows desktop and Android) is shaped by
Flutter's HarfBuzz engine and renders correctly. Only generated PDF files are
affected by this `pdf` package limitation.

## 6. Printing

`DocumentActions.printPdf(bytes, name)` uses the `printing` package, which opens
the system print dialog (Windows) or the Android print service. When printing is
unavailable, the caller falls back to the save dialog so the user still gets the
file.

## 7. Known limitations

* No per-payment receipt document (payment rows appear inside invoice/statement
  PDFs).
* Quote/quotation documents are not implemented.
* The header always uses the light-mode symbol; a dark-background variant would
  need a coloured page background first.
* Very long single words are wrapped at character level only if the package
  allows it; extremely long SKUs could overflow a narrow column.
