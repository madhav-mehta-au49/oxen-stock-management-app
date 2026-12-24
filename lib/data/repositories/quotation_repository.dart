import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/result.dart';
import '../../models/quotation.dart';
import 'audit_repository.dart';
import 'db.dart';

/// Outcome of saving a quotation: result + id + number.
typedef QuotationSaveResult = ({Result result, String id, String number});

/// Firestore access for the `quotations` collection. A quotation never changes
/// stock. Numbering is `OX/QT/<year>/NNNN` via `meta/counters`
/// (`qtYear`/`qtSeq`), with an optional manual override supplied by the form.
class QuotationRepository {
  const QuotationRepository();

  Stream<List<Quotation>> watchAll() => Db.quotations
      .orderBy('date', descending: true)
      .snapshots()
      .map(
        (s) => s.docs.map((d) => Quotation.fromMap(d.id, d.data())).toList(),
      );

  /// Next quotation number for display (not reserved). `OX/QT/<year>/NNNN`.
  Future<String> peekNextNumber(DateTime date) async {
    final snap = await Db.counters.get();
    final data = snap.data();
    final year = date.year;
    var seq = 0;
    if (data != null) {
      final storedYear = (data['qtYear'] as num?)?.toInt() ?? year;
      if (storedYear == year) {
        seq = (data['qtSeq'] as num?)?.toInt() ?? 0;
      }
    }
    return _number(year, seq + 1);
  }

  static String _number(int year, int seq) =>
      'OX/QT/$year/${seq.toString().padLeft(4, '0')}';

  static String _docId(int year, int seq) =>
      'OX-QT-$year-${seq.toString().padLeft(4, '0')}';

  /// Creates a quotation, or revises an existing one when [existing] is given.
  /// Revising keeps the same document/number and increments the revision count.
  Future<QuotationSaveResult> save(
    Quotation quotation, {
    required String byUser,
    String byName = '',
    Quotation? existing,
  }) async {
    if (quotation.lines.isEmpty) {
      return (
        result: Result.failure('Add at least one product to the quotation'),
        id: '',
        number: '',
      );
    }
    final isNew = existing == null;
    try {
      return await Db.instance.runTransaction<QuotationSaveResult>((tx) async {
        final year = quotation.date.year;
        var seq = 0;
        var docId = existing?.id ?? '';
        var autoNumber = existing?.number ?? '';
        var number = quotation.number.trim();

        if (isNew) {
          final countersSnap = await tx.get(Db.counters);
          if (countersSnap.exists) {
            final d = countersSnap.data()!;
            final storedYear = (d['qtYear'] as num?)?.toInt() ?? year;
            if (storedYear == year) {
              seq = (d['qtSeq'] as num?)?.toInt() ?? 0;
            }
          }
          seq += 1;
          autoNumber = _number(year, seq);
          docId = _docId(year, seq);
          if (number.isEmpty) number = autoNumber;
          tx.set(Db.counters, {
            'qtYear': year,
            'qtSeq': seq,
          }, SetOptions(merge: true));
        } else if (number.isEmpty) {
          number = existing.number;
        }

        final revisionCount = isNew ? 0 : existing.revisionCount + 1;
        final saved = Quotation(
          id: docId,
          number: number,
          date: quotation.date,
          billTo: quotation.billTo,
          shipTo: quotation.shipTo,
          sameAsBillTo: quotation.sameAsBillTo,
          lines: quotation.lines,
          revisionCount: revisionCount,
          notes: quotation.notes,
          createdBy: existing?.createdBy ?? byUser,
          createdByName: existing?.createdByName ?? byName,
          updatedBy: byUser,
          updatedByName: byName,
          revisedAt: isNew ? null : DateTime.now(),
        );
        tx.set(Db.quotations.doc(docId), saved.toMap());
        tx.set(
          Db.auditLog.doc(),
          AuditRepository.data(
            action: isNew ? 'created' : 'revised',
            entity: 'quotation',
            entityId: docId,
            entityLabel: '$number • ${quotation.billTo.name}',
            userId: byUser,
            userName: byName,
            remarks: isNew ? '' : 'Revision $revisionCount',
          ),
        );

        return (
          result: Result.success(
            isNew
                ? 'Quotation $number created'
                : 'Quotation $number revised (Rev $revisionCount)',
          ),
          id: docId,
          number: number,
        );
      });
    } catch (e) {
      return (result: Result.failure(firestoreMessage(e)), id: '', number: '');
    }
  }

  Future<Result> delete(
    Quotation quotation, {
    required String byUser,
    String byName = '',
  }) async {
    try {
      await Db.quotations.doc(quotation.id).delete();
      await const AuditRepository().log(
        action: 'deleted',
        entity: 'quotation',
        entityId: quotation.id,
        entityLabel: '${quotation.number} • ${quotation.billTo.name}',
        userId: byUser,
        userName: byName,
      );
      return Result.success('Quotation ${quotation.number} deleted');
    } catch (e) {
      return Result.failure(firestoreMessage(e));
    }
  }

  Stream<List<QuotationProduct>> watchProducts() => Db.quotationProducts
      .orderBy('name')
      .snapshots()
      .map(
        (s) => s.docs
            .map((d) => QuotationProduct.fromMap(d.data()))
            .where((p) => p.name.trim().isNotEmpty)
            .toList(),
      );

  /// Saves a custom quotation product so it can be reused later.
  Future<Result> addProduct(
    QuotationProduct product, {
    required String byUser,
    String byName = '',
  }) async {
    final name = product.name.trim();
    if (name.isEmpty) return Result.failure('Enter a product name');
    try {
      final existing = await Db.quotationProducts
          .where('name', isEqualTo: name)
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) {
        return Result.success('$name is already in the list');
      }
      await Db.quotationProducts.add({
        'name': name,
        'hsn': product.hsn.trim(),
        'createdBy': byUser,
        'createdByName': byName,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return Result.success('$name added to products');
    } catch (e) {
      return Result.failure(firestoreMessage(e));
    }
  }
}
