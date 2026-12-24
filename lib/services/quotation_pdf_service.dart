import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/challan.dart';
import '../models/company_profile.dart';
import '../models/quotation.dart';

/// Builds and shares the Quotation PDF using the Oxen quotation format:
/// green header/footer bars, Oxen logo, company details, Quote Date/No block,
/// Billing/Shipping addresses, grey-header item table with per-line GST,
/// totals, bank details and thank-you line.
class QuotationPdfService {
  const QuotationPdfService._();

  static const String pan = 'CIGPS7859K';

  // Colours taken from the reference template.
  static final PdfColor _green = PdfColor.fromInt(0xFFBDD94F);
  static final PdfColor _greyLine = PdfColor.fromInt(0xFF7C7C7C);
  static final PdfColor _rowGrey = PdfColor.fromInt(0xFFE0E0E0);
  static final PdfColor _quoteGrey = PdfColor.fromInt(0xFF636363);
  static final PdfColor _black = PdfColor.fromInt(0xFF000000);

  static pw.MemoryImage? _cachedLogo;

  static Future<pw.MemoryImage?> _logo() async {
    if (_cachedLogo != null) return _cachedLogo;
    for (final asset in const [
      'assets/icon/quotation_Logo.png',
      'assets/brand/oxen_logo.png',
    ]) {
      try {
        final data = await rootBundle.load(asset);
        _cachedLogo = pw.MemoryImage(data.buffer.asUint8List());
        return _cachedLogo;
      } catch (_) {
        // Try the next asset.
      }
    }
    return null;
  }

  static Future<Uint8List> build(Quotation q, CompanyProfile company) async {
    final logo = await _logo();
    final doc = pw.Document(
      title: 'Quotation ${q.number}',
      author: company.name,
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (context) => _page(q, company, logo),
      ),
    );
    return doc.save();
  }

  static Future<void> preview(Quotation q, CompanyProfile company) async {
    final bytes = await build(q, company);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> share(Quotation q, CompanyProfile company) async {
    final bytes = await build(q, company);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Quotation-${q.number.replaceAll('/', '-')}.pdf',
    );
  }

  // --------------------------------------------------------------- layout

  static pw.Widget _page(
    Quotation q,
    CompanyProfile company,
    pw.MemoryImage? logo,
  ) {
    const pageW = 595.28;
    const pageH = 841.89;
    const left = 18.0;
    const contentW = pageW - left * 2;

    return pw.SizedBox(
      width: pageW,
      height: pageH,
      child: pw.Stack(
        children: [
          // Decorative top green bars (with the central gap) + grey rule.
          _pos(
            left: left,
            top: 58.5,
            width: 372.5,
            height: 18.5,
            child: _fill(_green),
          ),
          _pos(
            left: 469,
            top: 58.5,
            width: contentW - (469 - left),
            height: 18.5,
            child: _fill(_green),
          ),
          _pos(
            left: left,
            top: 84,
            width: contentW,
            height: 3.5,
            child: _fill(_greyLine),
          ),
          // Decorative bottom grey rule + green bar.
          _pos(
            left: left,
            top: 794.5,
            width: contentW,
            height: 3.5,
            child: _fill(_greyLine),
          ),
          _pos(
            left: left,
            top: 805,
            width: contentW,
            height: 18.5,
            child: _fill(_green),
          ),
          // Oxen logo (wordmark).
          if (logo != null)
            _pos(
              left: 40,
              top: 106,
              width: 132,
              height: 46,
              child: pw.Image(
                logo,
                fit: pw.BoxFit.contain,
                alignment: pw.Alignment.centerLeft,
              ),
            ),
          // Quote title + date/no (top-right, starts near the bar gap).
          _pos(
            left: 392,
            top: 53,
            width: 180,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Quote',
                  style: pw.TextStyle(
                    font: pw.Font.helveticaBold(),
                    fontSize: 23.2,
                    color: _quoteGrey,
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Text(
                  'Date: ${_date(q.date)}',
                  style: pw.TextStyle(
                    font: pw.Font.helvetica(),
                    fontSize: 10.74,
                    color: _black,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Quote No.: ${q.number}',
                  style: pw.TextStyle(
                    font: pw.Font.helvetica(),
                    fontSize: 10.74,
                    color: _black,
                  ),
                ),
              ],
            ),
          ),
          // Company name, address, GSTIN and PAN.
          _pos(
            left: 29,
            top: 178,
            width: 330,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  company.name,
                  style: pw.TextStyle(
                    font: pw.Font.helveticaBold(),
                    fontSize: 11.6,
                    color: _black,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  company.address,
                  style: pw.TextStyle(
                    font: pw.Font.helvetica(),
                    fontSize: 10.74,
                    color: _black,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'GSTIN : ${company.gstin}',
                  style: pw.TextStyle(
                    font: pw.Font.helvetica(),
                    fontSize: 10.74,
                    color: _black,
                  ),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  'PAN : $pan',
                  style: pw.TextStyle(
                    font: pw.Font.helvetica(),
                    fontSize: 10.74,
                    color: _black,
                  ),
                ),
              ],
            ),
          ),
          // Billing + Shipping address blocks.
          _pos(
            left: 24.5,
            top: 292,
            width: 368,
            child: _addressBlock('Billing Address', q.billTo),
          ),
          _pos(
            left: 397,
            top: 292,
            width: 180,
            child: _addressBlock('Shipping Address', q.shipTo),
          ),
          // Table + totals + bank details + thank-you (flows below the table).
          _pos(
            left: left,
            top: 361,
            width: contentW,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _itemsTable(q),
                pw.SizedBox(height: 10),
                _totals(q),
                pw.SizedBox(height: 14),
                _bankDetails(company),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Thank you for your business !!',
                  style: pw.TextStyle(
                    font: pw.Font.helveticaBold(),
                    fontSize: 9.77,
                    color: _black,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Positioned _pos({
    required double left,
    required double top,
    double? width,
    double? height,
    required pw.Widget child,
  }) => pw.Positioned(
    left: left,
    top: top,
    child: pw.SizedBox(width: width, height: height, child: child),
  );

  static pw.Widget _fill(PdfColor color) => pw.Container(color: color);

  static pw.Widget _addressBlock(String label, ChallanParty party) {
    final regular = pw.TextStyle(
      font: pw.Font.helvetica(),
      fontSize: 10.74,
      color: _black,
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            font: pw.Font.helveticaBold(),
            fontSize: 10.74,
            color: _black,
          ),
        ),
        pw.SizedBox(height: 14),
        if (party.name.trim().isNotEmpty) pw.Text(party.name, style: regular),
        if (party.address.trim().isNotEmpty) ...[
          pw.SizedBox(height: 1),
          pw.Text(party.address, style: regular),
        ],
      ],
    );
  }

  // ------------------------------------------------------------- items table

  static const double _tableHeaderH = 23;
  static const double _bodyMinH = 224.5;
  static const double _rowH = 24;

  static const List<double?> _colWidths = [50, null, 64, 38, 42, 58, 66];
  static const List<pw.TextAlign> _colAligns = [
    pw.TextAlign.right,
    pw.TextAlign.left,
    pw.TextAlign.right,
    pw.TextAlign.center,
    pw.TextAlign.right,
    pw.TextAlign.right,
    pw.TextAlign.right,
  ];

  static pw.Widget _itemsTable(Quotation q) {
    final headerStyle = pw.TextStyle(
      font: pw.Font.helveticaBold(),
      fontSize: 9.2,
      color: _black,
    );
    final cellStyle = pw.TextStyle(
      font: pw.Font.helvetica(),
      fontSize: 9.4,
      color: _black,
    );
    const headers = [
      'Quantity',
      'Description of Goods & Services',
      'Price',
      'HSN',
      'GST %',
      'GST Amt',
      'Amount',
    ];

    pw.Widget sizedCell(int col, pw.Widget child) => _colWidths[col] == null
        ? pw.Expanded(child: child)
        : pw.SizedBox(width: _colWidths[col], child: child);

    final headerRow = pw.Container(
      height: _tableHeaderH,
      decoration: pw.BoxDecoration(
        color: _greyLine,
        border: pw.Border(bottom: pw.BorderSide(color: _black, width: 1)),
      ),
      child: pw.Row(
        children: [
          for (var c = 0; c < headers.length; c++)
            sizedCell(
              c,
              pw.Container(
                alignment: _alignment(_colAligns[c]),
                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                child: pw.Text(
                  headers[c],
                  style: headerStyle,
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                ),
              ),
            ),
        ],
      ),
    );

    final rowH = _rowH;
    final rowsH = q.lines.length * rowH;
    final bodyH = rowsH > _bodyMinH ? rowsH : _bodyMinH;

    List<String> textsFor(QuotationLine line) => [
      '${line.quantity}',
      line.description,
      _inr(line.price),
      line.hsn,
      _pct(line.gstRate),
      _inr(line.gstAmount),
      _inr(line.amount),
    ];

    final rows = <pw.Widget>[
      for (var i = 0; i < q.lines.length; i++)
        pw.Container(
          height: rowH,
          color: i.isOdd ? _rowGrey : null,
          child: pw.Row(
            children: [
              for (var c = 0; c < _colWidths.length; c++)
                sizedCell(
                  c,
                  pw.Container(
                    alignment: _alignment(_colAligns[c]),
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                    child: pw.Text(
                      textsFor(q.lines[i])[c],
                      style: cellStyle,
                      textAlign: _colAligns[c],
                      maxLines: c == 1 ? 2 : 1,
                      overflow: pw.TextOverflow.clip,
                    ),
                  ),
                ),
            ],
          ),
        ),
    ];

    // Full-height vertical column dividers (extend through the empty area).
    final dividers = pw.Row(
      children: [
        for (var c = 0; c < _colWidths.length; c++)
          sizedCell(
            c,
            pw.Container(
              decoration: c == _colWidths.length - 1
                  ? null
                  : pw.BoxDecoration(
                      border: pw.Border(
                        right: pw.BorderSide(color: _black, width: 1),
                      ),
                    ),
            ),
          ),
      ],
    );

    final body = pw.SizedBox(
      height: bodyH,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 0,
            top: 0,
            right: 0,
            child: pw.Column(children: rows),
          ),
          pw.Positioned(left: 0, top: 0, right: 0, bottom: 0, child: dividers),
        ],
      ),
    );

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _black, width: 1),
      ),
      child: pw.Column(children: [headerRow, body]),
    );
  }

  static pw.Alignment _alignment(pw.TextAlign align) => switch (align) {
    pw.TextAlign.right => pw.Alignment.centerRight,
    pw.TextAlign.center => pw.Alignment.center,
    _ => pw.Alignment.centerLeft,
  };

  // ---------------------------------------------------------------- totals

  static pw.Widget _totals(Quotation q) {
    final regular = pw.TextStyle(
      font: pw.Font.helvetica(),
      fontSize: 9.77,
      color: _black,
    );
    final bold = pw.TextStyle(
      font: pw.Font.helveticaBold(),
      fontSize: 9.77,
      color: _black,
    );
    final rows = <(String, String, bool)>[];
    rows.add(('Taxable Value', _inr(q.taxableValue), false));
    final rate = q.uniformGstRate;
    if (rate != null && rate > 0) {
      final half = rate / 2;
      final halfAmt = q.taxableValue * half / 100;
      rows.add(('CGST @ ${_pct(half)}', _inr(halfAmt), false));
      rows.add(('SGST @ ${_pct(half)}', _inr(halfAmt), false));
    } else {
      rows.add(('Total GST', _inr(q.totalGst), false));
    }
    rows.add(('Total', _inr(q.grandTotal), true));

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: 160,
        child: pw.Column(
          children: [
            for (final r in rows)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(r.$1, style: r.$3 ? bold : regular),
                    pw.Text(r.$2, style: r.$3 ? bold : regular),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ bank details

  static pw.Widget _bankDetails(CompanyProfile company) {
    final style = pw.TextStyle(
      font: pw.Font.helvetica(),
      fontSize: 9.77,
      color: _black,
    );
    final lines = [
      'Bank Details-',
      'A/C Name: ${company.bankAccountName}',
      'A/C NO: ${company.bankAccountNo}',
      'BANK: ${company.bankName}',
      'IFSC CODE: ${company.bankIfsc}',
      'Branch: ${company.bankBranch}',
    ];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final l in lines)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 1.0),
            child: pw.Text(l, style: style),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- helpers

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _pct(double v) {
    final s = v == v.roundToDouble()
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(2);
    return '$s%';
  }

  /// Indian-grouped amount, e.g. 1,76,249.70.
  static String _inr(double value) {
    final neg = value < 0;
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final whole = parts[0];
    String grouped;
    if (whole.length <= 3) {
      grouped = whole;
    } else {
      final last3 = whole.substring(whole.length - 3);
      var rest = whole.substring(0, whole.length - 3);
      final chunks = <String>[];
      while (rest.length > 2) {
        chunks.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) chunks.insert(0, rest);
      grouped = '${chunks.join(',')},$last3';
    }
    return '${neg ? '-' : ''}$grouped.${parts[1]}';
  }
}
