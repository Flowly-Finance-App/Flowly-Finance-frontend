import 'package:flowly_finance_app/features/home/presentation/widgets/transfer_json.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/pdf_actions.dart';
import '../../data/repository/transfer_repository_impl.dart';
import '../../domain/entities/transfer_entities.dart';

/// Receipt of one transfer (GET /transfers/receipt/:receiptNumber) with the
/// receipt PDF to open or share (GET /transfers/receipt/:receiptNumber/pdf).
///
/// [record] (from the transfer list) shows straight away; the receipt details
/// are added when they arrive.
Future<void> showTransferReceiptSheet(
  BuildContext context, {
  required String receiptNumber,
  TransferRecordEntity? record,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _TransferReceiptSheet(receiptNumber: receiptNumber, record: record),
  );
}

class _TransferReceiptSheet extends ConsumerStatefulWidget {
  final String receiptNumber;
  final TransferRecordEntity? record;
  const _TransferReceiptSheet({required this.receiptNumber, required this.record});

  @override
  ConsumerState<_TransferReceiptSheet> createState() => _TransferReceiptSheetState();
}

class _TransferReceiptSheetState extends ConsumerState<_TransferReceiptSheet> {
  late final Future<Map<String, dynamic>> _receipt;

  @override
  void initState() {
    super.initState();
    _receipt = ref.read(transferRepositoryProvider).fetchReceipt(widget.receiptNumber);
  }

  String _text(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      if (value is Map) {
        final name = toStr(pickFirst(asMap(value), const ['accountHolderName', 'name', 'fullName']));
        if (name.isNotEmpty) return name;
      } else {
        final text = value.toString().trim();
        if (text.isNotEmpty) return text;
      }
    }
    return '';
  }

  List<MapEntry<String, String>> _rows(Map<String, dynamic>? receipt) {
    final r = widget.record;
    final data = receipt == null ? const <String, dynamic>{} : flattenOneLevel(receipt);

    final amountText = _text(data, const ['amount', 'transferAmount']);
    final amount = amountText.isNotEmpty ? double.tryParse(amountText.replaceAll(',', '')) : r?.amount;
    final status = _text(data, const ['status']);
    final to = _text(data, const ['beneficiaryName', 'toAccountHolder', 'receiverName', 'toAccount', 'beneficiary']);
    final toAccount = _text(data, const ['toAccountNumber', 'beneficiaryAccountNumber', 'recipientAccountNumber']);
    final from = _text(data, const ['fromAccountNumber', 'senderAccountNumber', 'fromAccount']);
    final remarks = _text(data, const ['remarks', 'description', 'note']);
    final date = toDate(pickFirst(data, const ['createdAt', 'date', 'timestamp'])) ?? r?.createdAt;

    return [
      MapEntry('Receipt number', widget.receiptNumber),
      if (amount != null) MapEntry('Amount', formatInr(amount, decimals: 2)),
      if (status.isNotEmpty) MapEntry('Status', status) else if ((r?.status ?? '').isNotEmpty) MapEntry('Status', r!.status),
      if (to.isNotEmpty) MapEntry('To', to) else if ((r?.counterparty ?? '').isNotEmpty) MapEntry('To', r!.counterparty),
      if (toAccount.isNotEmpty) MapEntry('To account', toAccount) else if ((r?.counterpartyAccount ?? '').isNotEmpty) MapEntry('To account', r!.counterpartyAccount),
      if (from.isNotEmpty) MapEntry('From account', from),
      if (date != null) MapEntry('Date', formatDate(date)),
      if (remarks.isNotEmpty) MapEntry('Remarks', remarks),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _receipt,
          builder: (context, snapshot) {
            final rows = _rows(snapshot.hasData ? snapshot.data : null);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Transfer receipt', style: AppTextStyles.subheading)),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      for (final row in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(row.key, style: AppTextStyles.bodySecondary),
                              const SizedBox(width: AppSpacing.md),
                              Flexible(
                                child: Text(
                                  row.value,
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (snapshot.connectionState != ConnectionState.done)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text('Loading receipt details...', style: AppTextStyles.caption),
                  ),
                const SizedBox(height: AppSpacing.lg),
                PdfActions(
                  download: () => ref
                      .read(transferRepositoryProvider)
                      .downloadReceiptPdf(widget.receiptNumber),
                  shareText: 'Flowly Finance - transfer receipt ${widget.receiptNumber}',
                  shareSubject: 'Flowly Finance transfer receipt',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
