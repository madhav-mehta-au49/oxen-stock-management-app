import 'package:cloud_firestore/cloud_firestore.dart';

import 'challan.dart';

/// One quotation line (product with manual brand + capacity + per-line GST).
class QuotationLine {
  const QuotationLine({
    required this.product,
    this.brand = '',
    this.capacity = '',
    required this.quantity,
    required this.price,
    this.hsn = '',
    this.gstRate = 18,
  });

  final String product;
  final String brand;
  final String capacity;
  final int quantity;
  final double price;
  final String hsn;
  final double gstRate;

  double get amount => quantity * price;
  double get gstAmount => amount * gstRate / 100;
  double get total => amount + gstAmount;

  String get description => [
    product,
    if (brand.trim().isNotEmpty) brand.trim(),
    if (capacity.trim().isNotEmpty) capacity.trim(),
  ].join(' ');

  Map<String, dynamic> toMap() => {
    'product': product,
    'brand': brand,
    'capacity': capacity,
    'quantity': quantity,
    'price': price,
    'hsn': hsn,
    'gstRate': gstRate,
  };

  factory QuotationLine.fromMap(Map<String, dynamic> data) => QuotationLine(
    product: data['product'] as String? ?? '',
    brand: data['brand'] as String? ?? '',
    capacity: data['capacity'] as String? ?? '',
    quantity: (data['quantity'] as num?)?.toInt() ?? 0,
    price: (data['price'] as num?)?.toDouble() ?? 0,
    hsn: data['hsn'] as String? ?? '',
    gstRate: (data['gstRate'] as num?)?.toDouble() ?? 18,
  );

  QuotationLine copyWith({
    String? product,
    String? brand,
    String? capacity,
    int? quantity,
    double? price,
    String? hsn,
    double? gstRate,
  }) => QuotationLine(
    product: product ?? this.product,
    brand: brand ?? this.brand,
    capacity: capacity ?? this.capacity,
    quantity: quantity ?? this.quantity,
    price: price ?? this.price,
    hsn: hsn ?? this.hsn,
    gstRate: gstRate ?? this.gstRate,
  );
}

/// A general Quotation (sell products to a customer). Never affects stock.
class Quotation {
  const Quotation({
    required this.id,
    required this.number,
    required this.date,
    required this.billTo,
    required this.shipTo,
    this.sameAsBillTo = false,
    required this.lines,
    this.revisionCount = 0,
    this.notes = '',
    this.createdBy = '',
    this.createdByName = '',
    this.updatedBy = '',
    this.updatedByName = '',
    this.revisedAt,
  });

  final String id;
  final String number;
  final DateTime date;
  final ChallanParty billTo;
  final ChallanParty shipTo;
  final bool sameAsBillTo;
  final List<QuotationLine> lines;
  final int revisionCount;
  final String notes;
  final String createdBy;
  final String createdByName;
  final String updatedBy;
  final String updatedByName;
  final DateTime? revisedAt;

  double get taxableValue => lines.fold(0, (acc, l) => acc + l.amount);
  double get totalGst => lines.fold(0, (acc, l) => acc + l.gstAmount);
  double get grandTotal => taxableValue + totalGst;

  /// The single GST rate if every line shares one rate, else null.
  double? get uniformGstRate {
    if (lines.isEmpty) return null;
    final rates = lines.map((l) => l.gstRate).toSet();
    if (rates.length != 1) return null;
    return rates.first;
  }

  bool get isRevised => revisionCount > 0;

  Map<String, dynamic> toMap() => {
    'number': number,
    'date': Timestamp.fromDate(date),
    'billTo': billTo.toMap(),
    'shipTo': shipTo.toMap(),
    'sameAsBillTo': sameAsBillTo,
    'lines': lines.map((l) => l.toMap()).toList(),
    'revisionCount': revisionCount,
    'notes': notes,
    'createdBy': createdBy,
    'createdByName': createdByName,
    'updatedBy': updatedBy,
    'updatedByName': updatedByName,
    'revisedAt': revisedAt == null ? null : Timestamp.fromDate(revisedAt!),
    'taxableValue': taxableValue,
    'totalGst': totalGst,
    'grandTotal': grandTotal,
  };

  factory Quotation.fromMap(String id, Map<String, dynamic> data) => Quotation(
    id: id,
    number: data['number'] as String? ?? '',
    date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    billTo: ChallanParty.fromMap(
      (data['billTo'] as Map?)?.cast<String, dynamic>(),
    ),
    shipTo: ChallanParty.fromMap(
      (data['shipTo'] as Map?)?.cast<String, dynamic>(),
    ),
    sameAsBillTo: data['sameAsBillTo'] as bool? ?? false,
    lines: ((data['lines'] as List?) ?? const [])
        .map((e) => QuotationLine.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList(),
    revisionCount: (data['revisionCount'] as num?)?.toInt() ?? 0,
    notes: data['notes'] as String? ?? '',
    createdBy: data['createdBy'] as String? ?? '',
    createdByName: data['createdByName'] as String? ?? '',
    updatedBy: data['updatedBy'] as String? ?? '',
    updatedByName: data['updatedByName'] as String? ?? '',
    revisedAt: (data['revisedAt'] as Timestamp?)?.toDate(),
  );

  Quotation copyWith({
    String? id,
    String? number,
    DateTime? date,
    ChallanParty? billTo,
    ChallanParty? shipTo,
    bool? sameAsBillTo,
    List<QuotationLine>? lines,
    int? revisionCount,
    String? notes,
    String? createdBy,
    String? createdByName,
    String? updatedBy,
    String? updatedByName,
    DateTime? revisedAt,
  }) => Quotation(
    id: id ?? this.id,
    number: number ?? this.number,
    date: date ?? this.date,
    billTo: billTo ?? this.billTo,
    shipTo: shipTo ?? this.shipTo,
    sameAsBillTo: sameAsBillTo ?? this.sameAsBillTo,
    lines: lines ?? this.lines,
    revisionCount: revisionCount ?? this.revisionCount,
    notes: notes ?? this.notes,
    createdBy: createdBy ?? this.createdBy,
    createdByName: createdByName ?? this.createdByName,
    updatedBy: updatedBy ?? this.updatedBy,
    updatedByName: updatedByName ?? this.updatedByName,
    revisedAt: revisedAt ?? this.revisedAt,
  );
}

/// A quoteable product type (name + default HSN).
class QuotationProduct {
  const QuotationProduct(this.name, this.hsn);

  final String name;
  final String hsn;

  Map<String, dynamic> toMap() => {'name': name, 'hsn': hsn};

  factory QuotationProduct.fromMap(Map<String, dynamic> data) =>
      QuotationProduct(
        data['name'] as String? ?? '',
        data['hsn'] as String? ?? '',
      );

  static const List<QuotationProduct> defaults = [
    QuotationProduct('Lift Inverter', '8504'),
    QuotationProduct('Luminous Battery', '8504'),
    QuotationProduct('Amaron Quanta Battery', '8504'),
    QuotationProduct('Lithium ion Batteries', '8507'),
    QuotationProduct('Solar Hybrid Inverter', '8504'),
    QuotationProduct('Luminous Home UPS', '8504'),
    QuotationProduct('Online UPS', '8504'),
    QuotationProduct('Battery Rack & Interlinks', '7326'),
    QuotationProduct('Servo stabilizer', '8504'),
    QuotationProduct('Installation & transportation charges', '9954'),
  ];
}
