/// Company profile stored at `meta/company` — drives PDFs and Settings.
class CompanyProfile {
  const CompanyProfile({
    required this.name,
    required this.tagline,
    required this.address,
    required this.phone,
    required this.gstin,
    this.bankAccountName = defaultBankAccountName,
    this.bankAccountNo = defaultBankAccountNo,
    this.bankName = defaultBankName,
    this.bankIfsc = defaultBankIfsc,
    this.bankBranch = defaultBankBranch,
  });

  static const String defaultBankAccountName = 'OXEN ENERGIES';
  static const String defaultBankAccountNo = '777705799555';
  static const String defaultBankName = 'ICICI BANK';
  static const String defaultBankIfsc = 'ICIC0004675';
  static const String defaultBankBranch = 'GREENCITY, JAMNAGAR';

  final String name;
  final String tagline;
  final String address;
  final String phone;
  final String gstin;
  final String bankAccountName;
  final String bankAccountNo;
  final String bankName;
  final String bankIfsc;
  final String bankBranch;

  static const CompanyProfile fallback = CompanyProfile(
    name: 'Oxen Energies',
    tagline: 'Solar Equipment & EPC Supplies',
    address:
        'WAAREE SOLAR POWER CENTER, B/S ICICI BANK, HIRJI MISTRY ROAD, JAMNAGAR-361005',
    phone: '+91 88666 99444',
    gstin: '24CIGPS7859K1ZG',
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'tagline': tagline,
    'address': address,
    'phone': phone,
    'gstin': gstin,
    'bankAccountName': bankAccountName,
    'bankAccountNo': bankAccountNo,
    'bankName': bankName,
    'bankIfsc': bankIfsc,
    'bankBranch': bankBranch,
  };

  factory CompanyProfile.fromMap(Map<String, dynamic> data) {
    String read(String key, String fallbackValue) {
      final v = data[key] as String?;
      return (v == null || v.trim().isEmpty) ? fallbackValue : v;
    }

    return CompanyProfile(
      name: read('name', fallback.name),
      tagline: read('tagline', fallback.tagline),
      address: read('address', fallback.address),
      phone: read('phone', fallback.phone),
      gstin: read('gstin', fallback.gstin),
      bankAccountName: read('bankAccountName', defaultBankAccountName),
      bankAccountNo: read('bankAccountNo', defaultBankAccountNo),
      bankName: read('bankName', defaultBankName),
      bankIfsc: read('bankIfsc', defaultBankIfsc),
      bankBranch: read('bankBranch', defaultBankBranch),
    );
  }
}
