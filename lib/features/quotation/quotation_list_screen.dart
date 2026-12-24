import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/common.dart';
import '../../models/quotation.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quotation_providers.dart';
import 'quotation_form_screen.dart';
import 'quotation_preview_screen.dart';

/// List of general quotations (do not affect stock).
class QuotationListScreen extends ConsumerStatefulWidget {
  const QuotationListScreen({super.key});

  @override
  ConsumerState<QuotationListScreen> createState() =>
      _QuotationListScreenState();
}

class _QuotationListScreenState extends ConsumerState<QuotationListScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Quotation> _apply(List<Quotation> source) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source.where((x) {
      return x.number.toLowerCase().contains(q) ||
          x.billTo.name.toLowerCase().contains(q) ||
          x.billTo.address.toLowerCase().contains(q) ||
          x.billTo.phone.toLowerCase().contains(q) ||
          x.lines.any(
            (l) =>
                l.description.toLowerCase().contains(q) ||
                l.hsn.toLowerCase().contains(q),
          );
    }).toList();
  }

  void _openForm() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const QuotationFormScreen()),
    );
  }

  void _openPreview(Quotation q) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuotationPreviewScreen(quotationId: q.id, initial: q),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!canViewQuotations(ref)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Quotations')),
        body: const SafeArea(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'No access',
            message: 'You do not have permission to view quotations.',
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    final all = ref.watch(quotationsProvider);
    final list = _apply(all);
    final canCreate = can(ref, 'quotationCreate');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Quotations')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _openForm,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New quotation'),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: AppTextField(
                controller: _search,
                label: 'Search',
                hint: 'Quote no., customer or product',
                prefixIcon: Icons.search_rounded,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${list.length} quotation${list.length == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    'No stock effect',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: all.isEmpty
                  ? EmptyState(
                      icon: Icons.request_quote_outlined,
                      title: 'No quotations yet',
                      message: canCreate
                          ? 'Tap "New quotation" to create your first quote.'
                          : 'Quotations will appear here once created.',
                    )
                  : list.isEmpty
                  ? const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No matching quotations',
                      message: 'Try a different search.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _QuotationCard(
                        quotation: list[i],
                        onTap: () => _openPreview(list[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuotationCard extends StatelessWidget {
  const _QuotationCard({required this.quotation, required this.onTap});

  final Quotation quotation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = quotation;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  q.number,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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
          const SizedBox(height: 4),
          Text(
            q.billTo.name.isEmpty ? '—' : q.billTo.name,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 2),
          Text(
            '${Fmt.date(q.date)}  •  ${q.lines.length} item${q.lines.length == 1 ? '' : 's'}',
            style: theme.textTheme.bodySmall,
          ),
          const Divider(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Taxable ${Fmt.price(q.taxableValue)}  •  GST ${Fmt.price(q.totalGst)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                Fmt.price(q.grandTotal),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
