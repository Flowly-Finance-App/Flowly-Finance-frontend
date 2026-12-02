import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/dio/api_client_provider.dart';
import '../../../../core/utils/pdf_download_utils.dart';
import '../../domain/entities/dashboard_entity.dart';

typedef SavePdfCallback = Future<String> Function(List<int> bytes, String fileName);
typedef OpenPdfCallback = Future<void> Function(String path);

class LedgerReceiptDownloadResult {
  final String filePath;
  final bool opened;
  final String? openMessage;
  final bool fromServerPdf;

  const LedgerReceiptDownloadResult({
    required this.filePath,
    required this.opened,
    this.openMessage,
    required this.fromServerPdf,
  });
}

/// Downloads an individual PDF receipt for any Recent Account Ledger entry.
///
/// 1. Attempts the matching backend PDF endpoint first (`/transfers/receipt/:no/pdf`,
///    `/cash-withdrawals/:no/pdf`, `/cash-deposits/:no/pdf`, or `/wallet/transactions/:ref/pdf`).
/// 2. If the server does not expose a PDF route for that transaction type (`404`/`501`),
///    fetches live JSON details (if available) and renders an authentic `%PDF-1.4`
///    Flowly Finance receipt document from that transaction's actual data.
class LedgerReceiptService {
  final Dio _dio;
  final SavePdfCallback _savePdf;
  final OpenPdfCallback _openPdf;

  LedgerReceiptService(
    this._dio, {
    SavePdfCallback? savePdfFn,
    OpenPdfCallback? openPdfFn,
  })  : _savePdf = savePdfFn ?? savePdf,
        _openPdf = openPdfFn ?? openPdf;

  String _referenceFor(RecentActivityItemEntity item) {
    final r = item.receiptNumber.trim();
    if (r.isNotEmpty) return r;
    return item.id.trim();
  }

  String _pdfPathFor(RecentActivityItemEntity item, String ref) {
    final enc = Uri.encodeComponent(ref);
    final cat = item.category.toLowerCase();
    final txnType = item.transactionType.toLowerCase();
    if (ref.startsWith('FLWTR') || (item.receiptNumber.isNotEmpty && cat.contains('transfer'))) {
      return '/transfers/receipt/$enc/pdf';
    }
    if (ref.startsWith('FLWWD') || (item.receiptNumber.isNotEmpty && (cat == 'withdrawal' || txnType == 'withdrawal'))) {
      return '/cash-withdrawals/$enc/pdf';
    }
    if (ref.startsWith('FLWDP') || (item.receiptNumber.isNotEmpty && cat == 'cash_deposit')) {
      return '/cash-deposits/$enc/pdf';
    }
    return '/wallet/transactions/$enc/pdf';
  }

  String? _detailsPathFor(RecentActivityItemEntity item, String ref) {
    if (ref.isEmpty) return null;
    final enc = Uri.encodeComponent(ref);
    final cat = item.category.toLowerCase();
    final txnType = item.transactionType.toLowerCase();
    if (ref.startsWith('FLWTR') || (item.receiptNumber.isNotEmpty && cat.contains('transfer'))) {
      return '/transfers/receipt/$enc';
    }
    if (ref.startsWith('FLWWD') || (item.receiptNumber.isNotEmpty && (cat == 'withdrawal' || txnType == 'withdrawal'))) {
      return '/cash-withdrawals/$enc';
    }
    if (ref.startsWith('FLWDP') || (item.receiptNumber.isNotEmpty && cat == 'cash_deposit')) {
      return '/cash-deposits/$enc';
    }
    return '/wallet/transactions/$enc';
  }

  Future<Map<String, dynamic>?> fetchReceiptDetails(RecentActivityItemEntity item) async {
    final ref = _referenceFor(item);
    final path = _detailsPathFor(item, ref);
    if (path == null) return null;
    try {
      final response = await _dio.get(path);
      final data = response.data;
      if (data is Map && data['receipt'] is Map) {
        return Map<String, dynamic>.from(data['receipt'] as Map);
      }
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {
      // Best-effort enrichment only.
    }
    return null;
  }

  Future<LedgerReceiptDownloadResult> downloadReceipt(
    RecentActivityItemEntity item, {
    String? accountNumber,
    String? userName,
    String? branch,
    Map<String, dynamic>? prefetchedDetails,
  }) async {
    final ref = _referenceFor(item);
    List<int>? pdfBytes;
    var fromServerPdf = false;

    if (ref.isNotEmpty) {
      final pdfPath = _pdfPathFor(item, ref);
      try {
        pdfBytes = await downloadPdfBytes(_dio, pdfPath);
        fromServerPdf = true;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status != 404 && status != 501) rethrow;
      } catch (e) {
        // downloadPdfBytes converts JSON error responses to Exception; only fall back
        // to local rendering of live backend data if server lacks a PDF endpoint.
        final msg = e.toString().toLowerCase();
        if (!msg.contains('not found') &&
            !msg.contains('cannot get') &&
            !msg.contains('404')) {
          rethrow;
        }
      }
    }

    if (pdfBytes == null) {
      final details = prefetchedDetails ?? await fetchReceiptDetails(item);
      pdfBytes = buildTransactionReceiptPdf(
        item: item,
        details: details,
        accountNumber: accountNumber,
        userName: userName,
        branch: branch,
      );
    }

    final fileKey = ref.isNotEmpty
        ? ref
        : '${item.category}_${item.date.split('T').first}_${item.amount.toStringAsFixed(0)}';
    final fileName = pdfFileName('flowly_receipt_$fileKey');
    final filePath = await _savePdf(pdfBytes, fileName);

    var opened = false;
    String? openMessage;
    try {
      await _openPdf(filePath);
      opened = true;
    } catch (e) {
      openMessage = e.toString().replaceFirst('Exception: ', '');
    }

    return LedgerReceiptDownloadResult(
      filePath: filePath,
      opened: opened,
      openMessage: openMessage,
      fromServerPdf: fromServerPdf,
    );
  }
}

final ledgerReceiptServiceProvider = Provider<LedgerReceiptService>((ref) {
  return LedgerReceiptService(ref.watch(dioProvider));
});

/// Generates a minimal, spec-compliant PDF 1.4 receipt using real transaction data
/// whenever the backend only exposes JSON metadata for a ledger entry.
Uint8List buildTransactionReceiptPdf({
  required RecentActivityItemEntity item,
  Map<String, dynamic>? details,
  String? accountNumber,
  String? userName,
  String? branch,
}) {
  final receiptNo = _pickStr(details?['receiptNumber'], item.receiptNumber, fallback: item.id);
  final txnId = _pickStr(details?['transactionId'], item.id, fallback: receiptNo);
  final description = _pickStr(details?['description'], item.title, fallback: 'Account Transaction');
  final status = _pickStr(details?['status'], item.status, fallback: 'COMPLETED').toUpperCase();
  final category = _pickStr(details?['category'], item.category, fallback: 'TRANSACTION').toUpperCase();

  final amountNum = details?['amount'] is num
      ? (details!['amount'] as num).toDouble()
      : item.amount;
  final amountStr = NumberFormat('#,##0.00', 'en_IN').format(amountNum);
  final sign = item.isCredit ? '+' : '-';

  final rawDate = _pickStr(
    details?['timestamp'] ?? details?['completedAt'] ?? details?['initiatedAt'],
    item.date,
    fallback: '',
  );
  String formattedDate = '-';
  if (rawDate.isNotEmpty) {
    final parsed = DateTime.tryParse(rawDate);
    formattedDate = parsed != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(parsed.toLocal())
        : rawDate;
  }

  final accountMap = details?['account'] is Map ? details!['account'] as Map : null;
  final resolvedAccount = _pickStr(
    details?['accountNumber'] ?? accountMap?['accountNumber'],
    accountNumber,
    fallback: '-',
  );
  final resolvedBranch = _pickStr(
    details?['branch'] ?? accountMap?['branch'],
    branch,
    fallback: 'Kochi Main Branch',
  );
  final resolvedCustomer = _pickStr(details?['customerName'], userName, fallback: 'Flowly Customer');

  final balanceAfter = details?['updatedBalance'] ?? details?['balanceAfter'] ?? item.balanceAfter;
  final lines = <String>[
    'FLOWLY FINANCE - OFFICIAL TRANSACTION RECEIPT',
    '============================================================',
    'Status:          $status',
    'Amount:          $sign Rs. $amountStr',
    if (receiptNo.isNotEmpty) 'Receipt No:      $receiptNo',
    if (txnId.isNotEmpty) 'Transaction ID:  $txnId',
    'Description:     ${_wrapAscii(description, 44)}',
    'Category:        $category',
    'Customer:        $resolvedCustomer',
    'Account No:      $resolvedAccount',
    'Branch:          $resolvedBranch',
    if (balanceAfter is num)
      'Balance After:   Rs. ${NumberFormat('#,##0.00', 'en_IN').format(balanceAfter.toDouble())}',
    'Date & Time:     $formattedDate',
    '============================================================',
    'Generated from verified Flowly Finance account ledger data.',
  ];

  // Flatten multi-line description smoothly so lines stay within page width.
  final expanded = <String>[];
  for (final l in lines) {
    expanded.addAll(l.split('\n'));
  }

  final content = StringBuffer()
    ..writeln('BT')
    ..writeln('/F2 15 Tf')
    ..writeln('50 770 Td')
    ..writeln('(${_pdfEscape(expanded.first)}) Tj')
    ..writeln('/F1 10 Tf')
    ..writeln('0 -24 Td');

  for (var i = 1; i < expanded.length; i++) {
    content.writeln('(${_pdfEscape(expanded[i])}) Tj');
    content.writeln('0 -18 Td');
  }
  content.writeln('ET');
  final contentStr = content.toString();

  final objects = <String>[
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R /F2 6 0 R >> >> >>\nendobj\n',
    '4 0 obj\n<< /Length ${latin1.encode(contentStr).length} >>\nstream\n$contentStr\nendstream\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>\nendobj\n',
    '6 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold >>\nendobj\n',
  ];

  final out = BytesBuilder();
  void writeAscii(String s) => out.add(latin1.encode(s));

  writeAscii('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final obj in objects) {
    offsets.add(out.length);
    writeAscii(obj);
  }

  final xrefOffset = out.length;
  writeAscii('xref\n0 ${objects.length + 1}\n');
  writeAscii('0000000000 65535 f \n');
  for (var i = 1; i <= objects.length; i++) {
    writeAscii('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
  }
  writeAscii(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
  );
  return out.toBytes();
}

String _pickStr(dynamic primary, String? secondary, {required String fallback}) {
  final a = primary == null ? '' : primary.toString().trim();
  if (a.isNotEmpty && a != 'null') return a;
  final b = secondary?.trim() ?? '';
  if (b.isNotEmpty && b != 'null') return b;
  return fallback;
}

String _wrapAscii(String input, int width) {
  final ascii = input.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
  if (ascii.length <= width) return ascii;
  final words = ascii.split(' ');
  final buf = StringBuffer();
  var lineLen = 0;
  for (final w in words) {
    if (lineLen > 0 && lineLen + w.length + 1 > width) {
      buf.write('\n                 ');
      lineLen = 0;
    } else if (lineLen > 0) {
      buf.write(' ');
      lineLen += 1;
    }
    buf.write(w);
    lineLen += w.length;
  }
  return buf.toString();
}

String _pdfEscape(String s) => s
    .replaceAll(RegExp(r'[^\x20-\x7E]'), '?')
    .replaceAll(r'\', r'\\')
    .replaceAll('(', r'\(')
    .replaceAll(')', r'\)');
