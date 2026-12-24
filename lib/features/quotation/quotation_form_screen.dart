import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/toast.dart';
import '../../data/repositories/quotation_repository.dart';
import '../../models/challan.dart';
import '../../models/quotation.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quotation_providers.dart';
import '../../services/auth_service.dart';

/// Create a new quotation, or revise an existing one.
class QuotationFormScreen extends ConsumerStatefulWidget {
  const QuotationFormScreen({super.key, this.existing});

  /// When given, the form revises this quotation (increments revision count).
  final Quotation? existing;

  @override
  ConsumerState<QuotationFormScreen> createState() =>
      _QuotationFormScreenState();
}

class _QuotationFormScreenState extends ConsumerState<QuotationFormScreen> {
  final _repo = const QuotationRepository();

  final _number = TextEditingController();
  final _billName = TextEditingController();
  final _billAddress = TextEditingController();
  final _billPhone = TextEditingController();
  final _billGstin = TextEditingController();
  final _billContact = TextEditingController();
  final _shipName = TextEditingController();
  final _shipAddress = TextEditingController();
  final _shipPhone = TextEditingController();
  final _shipGstin = TextEditingController();
  final _shipContact = TextEditingController();

  DateTime _date = DateTime.now();
  bool _sameAsBillTo = true;
  bool _loadingNumber = true;
  bool _saving = false;
  String? _numberError;
  String? _partyError;
  List<QuotationLine> _lines = [];

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _number.text = ex.number;
      _date = ex.date;
      _setParty(
        ex.billTo,
        _billName,
        _billAddress,
        _billPhone,
        _billGstin,
        _billContact,
      );
      _setParty(
        ex.shipTo,
        _shipName,
        _shipAddress,
        _shipPhone,
        _shipGstin,
        _shipContact,
      );
      _sameAsBillTo = ex.sameAsBillTo;
      _lines = List<QuotationLine>.of(ex.lines);
      _loadingNumber = false;
    } else {
      _loadNextNumber();
    }
  }

  void _setParty(
    ChallanParty p,
    TextEditingController name,
    TextEditingController address,
    TextEditingController phone,
    TextEditingController gstin,
    TextEditingController contact,
  ) {
    name.text = p.name;
    address.text = p.address;
    phone.text = p.phone;
    gstin.text = p.gstin;
    contact.text = p.contactPerson;
  }

  Future<void> _loadNextNumber() async {
    try {
      final next = await _repo.peekNextNumber(DateTime.now());
      if (mounted) setState(() => _number.text = next);
    } catch (_) {
      // Leave blank; the repository assigns the number on save.
    } finally {
      if (mounted) setState(() => _loadingNumber = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _number,
      _billName,
      _billAddress,
      _billPhone,
      _billGstin,
      _billContact,
      _shipName,
      _shipAddress,
      _shipPhone,
      _shipGstin,
      _shipContact,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ChallanParty _party(
    TextEditingController name,
    TextEditingController address,
    TextEditingController phone,
    TextEditingController gstin,
    TextEditingController contact,
  ) => ChallanParty(
    name: name.text.trim(),
    address: address.text.trim(),
    phone: phone.text.trim(),
    gstin: gstin.text.trim(),
    contactPerson: contact.text.trim(),
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _addLine() async {
    final products =
        ref.read(quotationProductsProvider).value ?? QuotationProduct.defaults;
    final line = await AppSheet.show<QuotationLine>(
      context,
      title: 'Add product',
      subtitle: 'Choose a product and enter brand, capacity and price',
      builder: (_) => _LineSheet(products: products),
    );
    if (line != null && mounted) {
      setState(() => _lines = [..._lines, line]);
    }
  }

  Future<void> _editLine(int index) async {
    final products =
        ref.read(quotationProductsProvider).value ?? QuotationProduct.defaults;
    final line = await AppSheet.show<QuotationLine>(
      context,
      title: 'Edit product',
      builder: (_) => _LineSheet(products: products, initial: _lines[index]),
    );
    if (line != null && mounted) {
      setState(() {
        final next = List<QuotationLine>.of(_lines);
        next[index] = line;
        _lines = next;
      });
    }
  }

  Future<void> _save() async {
    final number = _number.text.trim();
    final billTo = _party(
      _billName,
      _billAddress,
      _billPhone,
      _billGstin,
      _billContact,
    );
    ChallanParty shipTo;
    if (_sameAsBillTo) {
      shipTo = billTo;
    } else {
      shipTo = _party(
        _shipName,
        _shipAddress,
        _shipPhone,
        _shipGstin,
        _shipContact,
      );
    }
    setState(() {
      _numberError = number.isEmpty ? 'Quote number is required' : null;
      _partyError = billTo.name.isEmpty ? 'Billing name is required' : null;
    });
    if (number.isEmpty || billTo.name.isEmpty) return;
    if (_lines.isEmpty) {
      AppToast.error(context, 'Add at least one product');
      return;
    }
    setState(() => _saving = true);
    final profile = ref.read(userProfileProvider).valueOrNull;
    final byUser = AuthService.currentUser?.email ?? 'Unknown user';
    final byName = profile == null || profile.displayName.isEmpty
        ? (profile?.username ?? byUser)
        : profile.displayName;

    final quote = Quotation(
      id: widget.existing?.id ?? '',
      number: number,
      date: _date,
      billTo: billTo,
      shipTo: shipTo,
      sameAsBillTo: _sameAsBillTo,
      lines: _lines,
    );
    final res = await _repo.save(
      quote,
      byUser: byUser,
      byName: byName,
      existing: widget.existing,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.result.ok) {
      AppToast.success(context, res.result.message);
      Navigator.of(context).pop(true);
    } else {
      AppToast.error(context, res.result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ex = widget.existing;
    final taxable = _lines.fold<double>(0, (a, l) => a + l.amount);
    final totalGst = _lines.fold<double>(0, (a, l) => a + l.gstAmount);
    final grandTotal = taxable + totalGst;
    final rates = _lines.map((l) => l.gstRate).toSet();
    final uniformRate = rates.length == 1 ? rates.first : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_isNew ? 'New quotation' : 'Revise quotation'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            if (ex != null) ...[
              AppCard(
                color: AppColors.infoSoft,
                child: Row(
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      color: AppColors.info,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Saving will mark this quotation as Revision '
                        '${ex.revisionCount + 1}.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text('Quote details', style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            AppTextField(
              controller: _number,
              label: 'Quote No.',
              hint: 'OX/QT/${_date.year}/0001',
              required: true,
              readOnly: _loadingNumber,
              suffix: _loadingNumber
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
              onChanged: (_) {
                if (_numberError != null) setState(() => _numberError = null);
              },
            ),
            if (_numberError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _numberError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.danger,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            AppPickerField(
              label: 'Quote date',
              value: Fmt.date(_date),
              prefixIcon: Icons.event_rounded,
              onTap: _pickDate,
            ),
            const SizedBox(height: 18),
            _partySection(
              theme,
              title: 'Billing address',
              name: _billName,
              address: _billAddress,
              phone: _billPhone,
              gstin: _billGstin,
              contact: _billContact,
              error: _partyError,
              onChanged: () {
                if (_partyError != null) setState(() => _partyError = null);
              },
            ),
            const SizedBox(height: 10),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _sameAsBillTo,
                onChanged: (v) => setState(() => _sameAsBillTo = v ?? false),
                title: Text(
                  'Shipping address same as billing',
                  style: theme.textTheme.bodyMedium,
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
            if (!_sameAsBillTo) ...[
              const SizedBox(height: 12),
              _partySection(
                theme,
                title: 'Shipping address',
                name: _shipName,
                address: _shipAddress,
                phone: _shipPhone,
                gstin: _shipGstin,
                contact: _shipContact,
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text('Products', style: theme.textTheme.titleSmall),
                ),
                Text(
                  '${_lines.length} item${_lines.length == 1 ? '' : 's'}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_lines.isEmpty)
              AppCard(
                child: Column(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      color: AppColors.textMuted,
                      size: 30,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No products added yet',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap "Add product" to add a line.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            for (var i = 0; i < _lines.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _LineCard(
                  line: _lines[i],
                  onTap: () => _editLine(i),
                  onRemove: () => setState(() {
                    final next = List<QuotationLine>.of(_lines)..removeAt(i);
                    _lines = next;
                  }),
                ),
              ),
            const SizedBox(height: 4),
            AppButton(
              label: 'Add product',
              icon: Icons.add_rounded,
              variant: AppButtonVariant.outline,
              dense: true,
              height: 46,
              onTap: _addLine,
            ),
            const SizedBox(height: 20),
            AppCard(
              child: Column(
                children: [
                  _totalRow(theme, 'Taxable value', taxable),
                  if (uniformRate != null && uniformRate > 0) ...[
                    _totalRow(
                      theme,
                      'CGST @ ${_pct(uniformRate / 2)}',
                      taxable * uniformRate / 200,
                    ),
                    _totalRow(
                      theme,
                      'SGST @ ${_pct(uniformRate / 2)}',
                      taxable * uniformRate / 200,
                    ),
                  ] else
                    _totalRow(theme, 'Total GST', totalGst),
                  const Divider(height: 20),
                  _totalRow(theme, 'Grand total', grandTotal, bold: true),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: _isNew
                  ? 'Create quotation'
                  : 'Save revision (Rev ${ex!.revisionCount + 1})',
              icon: _isNew ? Icons.check_rounded : Icons.save_rounded,
              loading: _saving,
              onTap: _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _partySection(
    ThemeData theme, {
    required String title,
    required TextEditingController name,
    required TextEditingController address,
    required TextEditingController phone,
    required TextEditingController gstin,
    required TextEditingController contact,
    String? error,
    VoidCallback? onChanged,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 12),
          AppTextField(
            controller: name,
            label: 'Name',
            required: true,
            textCapitalization: TextCapitalization.words,
            onChanged: onChanged == null ? null : (_) => onChanged(),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ),
          const SizedBox(height: 10),
          AppTextField(
            controller: address,
            label: 'Address',
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: phone,
            label: 'Phone',
            keyboardType: TextInputType.phone,
            prefixIcon: Icons.call_outlined,
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: gstin,
            label: 'GSTIN',
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: contact,
            label: 'Contact person',
            textCapitalization: TextCapitalization.words,
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    ThemeData theme,
    String label,
    double value, {
    bool bold = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style:
                (bold ? theme.textTheme.titleSmall : theme.textTheme.bodySmall)
                    ?.copyWith(color: bold ? null : AppColors.textSecondary),
          ),
        ),
        Text(
          Fmt.price(value),
          style: (bold ? theme.textTheme.titleSmall : theme.textTheme.bodySmall)
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

String _pct(double v) {
  final s = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(2);
  return '$s%';
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.line,
    required this.onTap,
    required this.onRemove,
  });

  final QuotationLine line;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${line.quantity} × ${Fmt.price(line.price)}  •  '
                  'GST ${_pct(line.gstRate)}  •  HSN ${line.hsn.isEmpty ? '—' : line.hsn}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'GST ${Fmt.price(line.gstAmount)}  •  Total ${Fmt.price(line.total)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet to add/edit one quotation line. Returns the edited line.
class _LineSheet extends ConsumerStatefulWidget {
  const _LineSheet({required this.products, this.initial});

  final List<QuotationProduct> products;
  final QuotationLine? initial;

  @override
  ConsumerState<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends ConsumerState<_LineSheet> {
  static const _addValue = '__add_new_product__';
  static const _gstOptions = [5.0, 12.0, 18.0, 28.0];

  late List<QuotationProduct> _products;
  String _product = '';
  final _brand = TextEditingController();
  final _capacity = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController();
  final _hsn = TextEditingController();
  double _gstRate = 18;
  String? _error;

  @override
  void initState() {
    super.initState();
    _products = List<QuotationProduct>.of(widget.products);
    final init = widget.initial;
    if (init != null) {
      _product = init.product;
      if (_products.every((p) => p.name != _product) && _product.isNotEmpty) {
        _products = [..._products, QuotationProduct(_product, init.hsn)];
      }
      _brand.text = init.brand;
      _capacity.text = init.capacity;
      _qty.text = '${init.quantity}';
      _price.text = _trimNum(init.price);
      _hsn.text = init.hsn;
      _gstRate = _gstOptions.contains(init.gstRate) ? init.gstRate : 18;
    } else if (_products.isNotEmpty) {
      _product = _products.first.name;
      _hsn.text = _products.first.hsn;
    }
  }

  String _trimNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _brand.dispose();
    _capacity.dispose();
    _qty.dispose();
    _price.dispose();
    _hsn.dispose();
    super.dispose();
  }

  void _onProductChanged(String? value) {
    if (value == null) return;
    if (value == _addValue) {
      _addNewProduct();
      return;
    }
    setState(() {
      _product = value;
      for (final p in _products) {
        if (p.name == value) {
          _hsn.text = p.hsn;
          break;
        }
      }
    });
  }

  Future<void> _addNewProduct() async {
    final name = TextEditingController();
    final hsn = TextEditingController();
    String? error;
    final added = await showDialog<QuotationProduct>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('New product'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Product name',
                  hintText: 'e.g. Solar Panel 540Wp',
                  errorText: error,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hsn,
                decoration: const InputDecoration(
                  labelText: 'HSN (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (name.text.trim().isEmpty) {
                  setDialog(() => error = 'Enter a product name');
                  return;
                }
                Navigator.of(
                  ctx,
                ).pop(QuotationProduct(name.text.trim(), hsn.text.trim()));
              },
              child: const Text('Save & select'),
            ),
          ],
        ),
      ),
    );
    if (added == null) return;
    final profile = ref.read(userProfileProvider).valueOrNull;
    final byUser = AuthService.currentUser?.email ?? 'Unknown user';
    final byName = profile == null || profile.displayName.isEmpty
        ? (profile?.username ?? byUser)
        : profile.displayName;
    final res = await const QuotationRepository().addProduct(
      added,
      byUser: byUser,
      byName: byName,
    );
    if (!mounted) return;
    if (!res.ok) {
      AppToast.error(context, res.message);
      return;
    }
    setState(() {
      if (_products.every((p) => p.name != added.name)) {
        _products = [..._products, added];
      }
      _product = added.name;
      _hsn.text = added.hsn;
      _error = null;
    });
  }

  void _done() {
    if (_product.trim().isEmpty) {
      setState(() => _error = 'Choose a product');
      return;
    }
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    final price = double.tryParse(_price.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _error = 'Quantity must be more than 0');
      return;
    }
    if (price < 0) {
      setState(() => _error = 'Enter a valid price');
      return;
    }
    Navigator.of(context).pop(
      QuotationLine(
        product: _product.trim(),
        brand: _brand.text.trim(),
        capacity: _capacity.text.trim(),
        quantity: qty,
        price: price,
        hsn: _hsn.text.trim(),
        gstRate: _gstRate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    final price = double.tryParse(_price.text.trim()) ?? 0;
    final amount = qty * price;
    final gstAmount = amount * _gstRate / 100;
    final items = [for (final p in _products) p.name, _addValue];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(_product),
          initialValue: _product.isEmpty ? null : _product,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Product'),
          items: [
            for (final name in items)
              DropdownMenuItem(
                value: name,
                child: Text(
                  name == _addValue ? '＋ Add new product…' : name,
                  overflow: TextOverflow.ellipsis,
                  style: name == _addValue
                      ? const TextStyle(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w600,
                        )
                      : null,
                ),
              ),
          ],
          onChanged: _onProductChanged,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: _brand,
          label: 'Brand',
          hint: 'e.g. Luminous',
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 10),
        AppTextField(
          controller: _capacity,
          label: 'Capacity',
          hint: 'e.g. 6kva 72VDC / 100Ah 12V',
          textCapitalization: TextCapitalization.characters,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _qty,
                label: 'Quantity',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                controller: _price,
                label: 'Price (per unit)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                controller: _hsn,
                label: 'HSN',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<double>(
                key: ValueKey(_gstRate),
                initialValue: _gstRate,
                decoration: const InputDecoration(labelText: 'GST %'),
                items: [
                  for (final g in _gstOptions)
                    DropdownMenuItem(value: g, child: Text(_pct(g))),
                ],
                onChanged: (v) => setState(() => _gstRate = v ?? 18),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppTheme.radius),
          ),
          child: Column(
            children: [
              _row(theme, 'Amount (taxable)', Fmt.price(amount)),
              _row(theme, 'GST @ ${_pct(_gstRate)}', Fmt.price(gstAmount)),
              const Divider(height: 16),
              _row(
                theme,
                'Line total',
                Fmt.price(amount + gstAmount),
                bold: true,
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
              ),
            ),
          ),
        const SizedBox(height: 16),
        AppButton(
          label: widget.initial == null ? 'Add product' : 'Update product',
          icon: Icons.check_rounded,
          onTap: _done,
        ),
      ],
    );
  }

  Widget _row(
    ThemeData theme,
    String label,
    String value, {
    bool bold = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: (bold
              ? theme.textTheme.titleSmall
              : theme.textTheme.bodySmall),
        ),
        Text(
          value,
          style: (bold ? theme.textTheme.titleSmall : theme.textTheme.bodySmall)
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
