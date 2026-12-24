import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/toast.dart';
import '../../data/repositories/quotation_repository.dart';
import '../../models/challan.dart';
import '../../models/company_profile.dart';
import '../../models/quotation.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quotation_providers.dart';
import '../../providers/settings_providers.dart';
import '../../services/auth_service.dart';
import '../../services/quotation_pdf_service.dart';
import 'quotation_form_screen.dart';

/// View a quotation, share its PDF, revise it (with an incremented revision
/// count) or delete it.
class QuotationPreviewScreen extends ConsumerStatefulWidget {
  const QuotationPreviewScreen({
    super.key,
    required this.quotationId,
    this.initial,
  });

  final String quotationId;
  final Quotation? initial;

  @override
  ConsumerState<QuotationPreviewScreen> createState() =>
      _QuotationPreviewScreenState();
}

class _QuotationPreviewScreenState
    extends ConsumerState<QuotationPreviewScreen> {
  bool _working = false;

  CompanyProfile get _company =>
      ref.read(companyProfileProvider).valueOrNull ?? CompanyProfile.fallback;

  String get _byUser => AuthService.currentUser?.email ?? 'Unknown user';

  String get _byName {
    final p = ref.read(userProfileProvider).valueOrNull;
    if (p == null) return _byUser;
    return p.displayName.isNotEmpty ? p.displayName : p.username;
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _working = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          'Could not generate the PDF. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _delete(Quotation q) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete quotation?'),
        content: Text(
          '${q.number} will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final res = await const QuotationRepository().delete(
      q,
      byUser: _byUser,
      byName: _byName,
    );
    if (!mounted) return;
    if (res.ok) {
      AppToast.success(context, res.message);
      Navigator.of(context).pop();
    } else {
      AppToast.error(context, res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Quotation? maybe = widget.initial;
    for (final q in ref.watch(quotationsProvider)) {
      if (q.id == widget.quotationId) {
        maybe = q;
        break;
      }
    }
    final canEdit = can(ref, 'quotationEdit');
    final canDelete = can(ref, 'quotationDelete');

    if (maybe == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Quotation')),
        body: const EmptyState(
          icon: Icons.request_quote_outlined,
          title: 'Quotation not found',
        ),
      );
    }
    final q = maybe;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quotation'),
        actions: [
          IconButton(
            tooltip: 'Preview PDF',
            onPressed: _working
                ? null
                : () => _run(() => QuotationPdfService.preview(q, _company)),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.navyGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.request_quote_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quotation',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          q.number,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              Fmt.date(q.date),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                            if (q.isRevised)
                              StatusPill(
                                label: 'REVISED ×${q.revisionCount}',
                                color: AppColors.warning,
                                bg: AppColors.warningSoft,
                                icon: Icons.history_rounded,
                                dense: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _partyCard(theme, 'Billing Address', q.billTo),
            const SizedBox(height: 12),
            _partyCard(theme, 'Shipping Address', q.shipTo),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Products', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  for (var i = 0; i < q.lines.length; i++) ...[
                    if (i > 0) const Divider(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                q.lines[i].description,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${q.lines[i].quantity} × ${Fmt.price(q.lines[i].price)}'
                                '  •  GST ${_pct(q.lines[i].gstRate)}'
                                '${q.lines[i].hsn.isEmpty ? '' : '  •  HSN ${q.lines[i].hsn}'}',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'GST ${Fmt.price(q.lines[i].gstAmount)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Fmt.price(q.lines[i].amount),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 22),
                  _totalRow(theme, 'Taxable Value', q.taxableValue),
                  if (q.uniformGstRate != null && q.uniformGstRate! > 0) ...[
                    _totalRow(
                      theme,
                      'CGST @ ${_pct(q.uniformGstRate! / 2)}',
                      q.taxableValue * q.uniformGstRate! / 200,
                    ),
                    _totalRow(
                      theme,
                      'SGST @ ${_pct(q.uniformGstRate! / 2)}',
                      q.taxableValue * q.uniformGstRate! / 200,
                    ),
                  ] else
                    _totalRow(theme, 'Total GST', q.totalGst),
                  const SizedBox(height: 6),
                  _totalRow(theme, 'Grand Total', q.grandTotal, bold: true),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bank Details-', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(
                    'A/C Name: ${_company.bankAccountName}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    'A/C NO: ${_company.bankAccountNo}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    'BANK: ${_company.bankName}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    'IFSC CODE: ${_company.bankIfsc}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    'Branch: ${_company.bankBranch}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            AppButton(
              label: 'Share PDF',
              icon: Icons.share_rounded,
              loading: _working,
              onTap: () => _run(() => QuotationPdfService.share(q, _company)),
            ),
            if (canEdit || canDelete) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (canEdit)
                    Expanded(
                      child: AppButton(
                        label: 'Revise',
                        dense: true,
                        height: 48,
                        variant: AppButtonVariant.outline,
                        icon: Icons.edit_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => QuotationFormScreen(existing: q),
                          ),
                        ),
                      ),
                    ),
                  if (canEdit && canDelete) const SizedBox(width: 10),
                  if (canDelete)
                    Expanded(
                      child: AppButton(
                        label: 'Delete',
                        dense: true,
                        height: 48,
                        variant: AppButtonVariant.danger,
                        icon: Icons.delete_outline_rounded,
                        onTap: () => _delete(q),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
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

  Widget _partyCard(ThemeData theme, String title, ChallanParty party) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          Text(
            party.name.isEmpty ? '—' : party.name,
            style: theme.textTheme.titleSmall,
          ),
          if (party.address.isNotEmpty)
            Text(party.address, style: theme.textTheme.bodySmall),
          if (party.phone.isNotEmpty)
            Text(party.phone, style: theme.textTheme.bodySmall),
          if (party.gstin.isNotEmpty)
            Text('GSTIN: ${party.gstin}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

String _pct(double v) {
  final s = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(2);
  return '$s%';
}
