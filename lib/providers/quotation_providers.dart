import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/quotation_repository.dart';
import '../models/quotation.dart';
import 'auth_providers.dart';

const _repo = QuotationRepository();

final quotationsStreamProvider = StreamProvider<List<Quotation>>((ref) {
  return _repo.watchAll().handleError((Object e, StackTrace st) {
    // ignore: avoid_print
    print('FIRESTORE quotationsStream ERROR: $e');
  });
});

/// Quotations visible to the signed-in user: admins see all; everyone else
/// only sees the quotations they created.
final quotationsProvider = Provider<List<Quotation>>((ref) {
  final all = ref.watch(quotationsStreamProvider).value ?? const <Quotation>[];
  final profile = ref.watch(userProfileProvider).valueOrNull;
  if (profile?.isAdmin ?? false) return all;
  final email = ref.watch(authStateProvider).value?.email;
  if (email == null) return const <Quotation>[];
  return all.where((q) => q.createdBy == email).toList();
});

/// Built-in default products merged with any custom products saved from the
/// quotation form.
final quotationProductsProvider = Provider<AsyncValue<List<QuotationProduct>>>((
  ref,
) {
  final custom = ref.watch(_customQuotationProductsProvider);
  return custom.whenData((list) {
    final seen = <String>{};
    final out = <QuotationProduct>[];
    for (final p in [...QuotationProduct.defaults, ...list]) {
      final key = p.name.trim().toLowerCase();
      if (seen.add(key)) out.add(p);
    }
    return out;
  });
});

final _customQuotationProductsProvider = StreamProvider<List<QuotationProduct>>(
  (ref) {
    return const QuotationRepository().watchProducts().handleError((
      Object e,
      StackTrace st,
    ) {
      // ignore: avoid_print
      print('FIRESTORE quotationProducts ERROR: $e');
    });
  },
);
