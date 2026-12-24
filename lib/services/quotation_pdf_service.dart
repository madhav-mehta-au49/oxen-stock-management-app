import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/challan.dart';
import '../models/company_profile.dart';
import '../models/quotation.dart';

/// Builds and shares the Quotation PDF. Uses per-line GST and only shows a
/// CGST/SGST split when every line shares a single GST rate.
class QuotationPdfService {
  const QuotationPdfService._();

  static const String pan = 'CIGPS7859K';
  static const String bankName = 'Kotak Mahindra Bank, Town Hall, Jamnagar';
  static const String bankAccount = '8866699444';
  static const String bankIfsc = 'KKBK0000829';

  static final pw.Font _bold = pw.Font.helveticaBold();
  static final pw.Font _regular = pw.Font.helvetica();

  static Future<Uint8List> build(Quotation q, CompanyProfile company) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
        build: (_) => _page(q, company),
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

  static pw.Widget _page(Quotation q, CompanyProfile company) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _header(company),
        pw.SizedBox(height: 10),
        pw.Container(height: 0.8, color: PdfColors.grey600),
        pw.SizedBox(height: 10),
        _dateNoRow(q),
        pw.SizedBox(height: 10),
        _addressRow(q),
        pw.SizedBox(height: 12),
        _itemsTable(q),
        pw.SizedBox(height: 10),
        _totals(q),
        pw.SizedBox(height: 16),
        _bankDetails(),
        pw.SizedBox(height: 18),
        pw.Center(
          child: pw.Text(
            'Thank you for your business !!',
            style: pw.TextStyle(font: _bold, fontSize: 10.5),
          ),
        ),
      ],
    );
  }

  static pw.Widget _header(CompanyProfile company) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(company.name, style: pw.TextStyle(font: _bold, fontSize: 20)),
        pw.SizedBox(height: 2),
        pw.Text(
          company.address,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(font: _regular, fontSize: 9.5),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          'GSTIN: ${company.gstin}    PAN: $pan',
          style: pw.TextStyle(font: _regular, fontSize: 9.5),
        ),
      ],
    );
  }

  static pw.Widget _dateNoRow(Quotation q) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Quote Date: ${_date(q.date)}',
          style: pw.TextStyle(font: _bold, fontSize: 10),
        ),
        pw.Text(
          'Quote No: ${q.number}',
          style: pw.TextStyle(font: _bold, fontSize: 10),
        ),
      ],
    );
  }

  static pw.Widget _addressRow(Quotation q) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: _addressBlock('Billing Address', q.billTo)),
        pw.SizedBox(width: 16),
        pw.Expanded(child: _addressBlock('Shipping Address', q.shipTo)),
      ],
    );
  }

  static pw.Widget _addressBlock(String label, ChallanParty party) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(font: _bold, fontSize: 10)),
        pw.SizedBox(height: 2),
        if (party.name.trim().isNotEmpty)
          pw.Text(party.name, style: pw.TextStyle(font: _bold, fontSize: 9.5)),
        if (party.address.trim().isNotEmpty)
          pw.Text(
            party.address,
            style: pw.TextStyle(font: _regular, fontSize: 9),
          ),
        if (party.phone.trim().isNotEmpty)
          pw.Text(
            'Ph: ${party.phone}',
            style: pw.TextStyle(font: _regular, fontSize: 9),
          ),
        if (party.gstin.trim().isNotEmpty)
          pw.Text(
            'GSTIN: ${party.gstin}',
            style: pw.TextStyle(font: _regular, fontSize: 9),
          ),
      ],
    );
  }

  static pw.Widget _itemsTable(Quotation q) {
    final headerStyle = pw.TextStyle(
      font: _bold,
      fontSize: 8.6,
      color: PdfColors.white,
    );
    final cellStyle = pw.TextStyle(font: _regular, fontSize: 8.6);
    final boldCell = pw.TextStyle(font: _bold, fontSize: 8.6);

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.6),
      columnWidths: const {
        0: pw.FixedColumnWidth(30),
        1: pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(58),
        3: pw.FixedColumnWidth(38),
        4: pw.FixedColumnWidth(34),
        5: pw.FixedColumnWidth(54),
        6: pw.FixedColumnWidth(62),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            color: PdfColor.fromInt(0xFF1F3A5F),
          ),
          children: [
            _cell('Qty', headerStyle, align: pw.TextAlign.center),
            _cell('Description of Goods & Services', headerStyle),
            _cell('Price', headerStyle, align: pw.TextAlign.right),
            _cell('HSN', headerStyle, align: pw.TextAlign.center),
            _cell('GST %', headerStyle, align: pw.TextAlign.right),
            _cell('GST Amt', headerStyle, align: pw.TextAlign.right),
            _cell('Amount', headerStyle, align: pw.TextAlign.right),
          ],
        ),
        for (final l in q.lines)
          pw.TableRow(
            children: [
              _cell('${l.quantity}', cellStyle, align: pw.TextAlign.center),
              _cell(l.description, cellStyle),
              _cell(_inr(l.price), cellStyle, align: pw.TextAlign.right),
              _cell(l.hsn, cellStyle, align: pw.TextAlign.center),
              _cell(_pct(l.gstRate), cellStyle, align: pw.TextAlign.right),
              _cell(_inr(l.gstAmount), cellStyle, align: pw.TextAlign.right),
              _cell(_inr(l.amount), boldCell, align: pw.TextAlign.right),
            ],
          ),
      ],
    );
  }

  static pw.Widget _cell(
    String text,
    pw.TextStyle style, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(text, style: style, textAlign: align),
    );
  }

  static pw.Widget _totals(Quotation q) {
    final rows = <(String, String, bool)>[];
    rows.add(('Taxable Value', _inr(q.taxableValue), false));
    final rate = q.uniformGstRate;
    if (rate != null && rate > 0) {
      final half = rate / 2;
      final cgst = q.taxableValue * half / 100;
      final sgst = q.taxableValue * half / 100;
      rows.add(('CGST @ ${_pct(half)}', _inr(cgst), false));
      rows.add(('SGST @ ${_pct(half)}', _inr(sgst), false));
    } else {
      rows.add(('Total GST', _inr(q.totalGst), false));
    }
    rows.add(('Grand Total', 'Rs. ${_inr(q.grandTotal)}', true));

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: 250,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey500, width: 0.6),
        ),
        child: pw.Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: rows[i].$3 ? const PdfColor.fromInt(0xFFF0F4F8) : null,
                  border: i == rows.length - 1
                      ? null
                      : const pw.Border(
                          bottom: pw.BorderSide(
                            color: PdfColors.grey400,
                            width: 0.5,
                          ),
                        ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      rows[i].$1,
                      style: pw.TextStyle(
                        font: rows[i].$3 ? _bold : _regular,
                        fontSize: 9.5,
                      ),
                    ),
                    pw.Text(
                      rows[i].$2,
                      style: pw.TextStyle(
                        font: rows[i].$3 ? _bold : _regular,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _bankDetails() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey500, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Bank Details',
            style: pw.TextStyle(font: _bold, fontSize: 9.5),
          ),
          pw.SizedBox(height: 2),
          pw.Text(bankName, style: pw.TextStyle(font: _regular, fontSize: 9)),
          pw.Text(
            'A/C : $bankAccount',
            style: pw.TextStyle(font: _regular, fontSize: 9),
          ),
          pw.Text(
            'IFSC : $bankIfsc',
            style: pw.TextStyle(font: _regular, fontSize: 9),
          ),
        ],
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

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
    var whole = parts[0];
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
