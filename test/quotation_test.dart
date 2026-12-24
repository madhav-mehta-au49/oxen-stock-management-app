import 'package:flutter_test/flutter_test.dart';

import 'package:oxen_solar_stock/models/challan.dart';
import 'package:oxen_solar_stock/models/company_profile.dart';
import 'package:oxen_solar_stock/models/quotation.dart';
import 'package:oxen_solar_stock/services/quotation_pdf_service.dart';

Quotation _quotation({List<QuotationLine>? lines, int revisionCount = 0}) =>
    Quotation(
      id: 'OX-QT-2026-0001',
      number: 'OX/QT/2026/0001',
      date: DateTime(2026, 10, 1),
      billTo: const ChallanParty(
        name: 'Rameshbhai Patel',
        address: 'Jamnagar, Gujarat',
        phone: '9876543210',
        gstin: '24ABCDE1234F1Z5',
        contactPerson: 'Rameshbhai',
      ),
      shipTo: const ChallanParty(
        name: 'Rameshbhai Patel',
        address: 'Jamnagar, Gujarat',
        phone: '9876543210',
        gstin: '24ABCDE1234F1Z5',
        contactPerson: 'Rameshbhai',
      ),
      sameAsBillTo: true,
      lines:
          lines ??
          const [
            QuotationLine(
              product: 'Lift Inverter',
              brand: 'Luminous',
              capacity: '6kva 72VDC',
              quantity: 1,
              price: 81915,
              hsn: '8504',
              gstRate: 18,
            ),
            QuotationLine(
              product: 'Installation & transportation charges',
              quantity: 1,
              price: 5000,
              hsn: '9954',
              gstRate: 5,
            ),
          ],
      revisionCount: revisionCount,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('quotation line computes amount, GST and description', () {
    const line = QuotationLine(
      product: 'Lift Inverter',
      brand: 'Luminous',
      capacity: '6kva 72VDC',
      quantity: 2,
      price: 1000,
      hsn: '8504',
      gstRate: 18,
    );
    expect(line.amount, 2000);
    expect(line.gstAmount, closeTo(360, 0.001));
    expect(line.total, closeTo(2360, 0.001));
    expect(line.description, 'Lift Inverter Luminous 6kva 72VDC');

    final map = line.toMap();
    final back = QuotationLine.fromMap(map);
    expect(back.product, 'Lift Inverter');
    expect(back.brand, 'Luminous');
    expect(back.capacity, '6kva 72VDC');
    expect(back.quantity, 2);
    expect(back.price, 1000);
    expect(back.hsn, '8504');
    expect(back.gstRate, 18);
  });

  test('quotation totals with mixed GST rates', () {
    final q = _quotation();
    expect(q.taxableValue, closeTo(86915, 0.001));
    expect(q.totalGst, closeTo(81915 * 0.18 + 5000 * 0.05, 0.001));
    expect(q.grandTotal, closeTo(q.taxableValue + q.totalGst, 0.001));
    expect(q.uniformGstRate, isNull);
    expect(q.isRevised, isFalse);
  });

  test('quotation detects a single uniform GST rate', () {
    final q = _quotation(
      lines: const [
        QuotationLine(
          product: 'Lift Inverter',
          quantity: 1,
          price: 81915,
          hsn: '8504',
          gstRate: 18,
        ),
        QuotationLine(
          product: 'Amaron Quanta Battery',
          quantity: 6,
          price: 10500,
          hsn: '8504',
          gstRate: 18,
        ),
      ],
    );
    expect(q.uniformGstRate, 18);
    expect(q.totalGst, closeTo(26084.7, 0.001));
  });

  test('quotation serialization round-trips', () {
    final q = _quotation(revisionCount: 2);
    expect(q.isRevised, isTrue);
    final map = q.toMap();
    final back = Quotation.fromMap(q.id, map);
    expect(back.number, q.number);
    expect(back.billTo.name, q.billTo.name);
    expect(back.lines.length, 2);
    expect(back.revisionCount, 2);
    expect(back.grandTotal, closeTo(q.grandTotal, 0.01));
  });

  test('default quotation products are present', () {
    final names = QuotationProduct.defaults.map((p) => p.name).toList();
    expect(names, contains('Lift Inverter'));
    expect(names, contains('Installation & transportation charges'));
    expect(names.length, 10);
  });

  test('quotation PDF builds for mixed and uniform rates', () async {
    final company = CompanyProfile.fallback;
    final mixed = await QuotationPdfService.build(_quotation(), company);
    expect(mixed.length, greaterThan(1000));

    final uniform = await QuotationPdfService.build(
      _quotation(
        lines: const [
          QuotationLine(
            product: 'Lift Inverter',
            quantity: 1,
            price: 81915,
            hsn: '8504',
            gstRate: 18,
          ),
        ],
      ),
      company,
    );
    expect(uniform.length, greaterThan(1000));
  });

  test(
    'bank details come from the company profile with the expected defaults',
    () {
      expect(QuotationPdfService.pan, 'CIGPS7859K');
      const c = CompanyProfile.fallback;
      expect(c.bankAccountName, 'OXEN ENERGIES');
      expect(c.bankAccountNo, '777705799555');
      expect(c.bankName, 'ICICI BANK');
      expect(c.bankIfsc, 'ICIC0004675');
      expect(c.bankBranch, contains('GREENCITY'));
      final back = CompanyProfile.fromMap(const {'name': 'Oxen Energies'});
      expect(back.bankAccountNo, '777705799555');
    },
  );
}
