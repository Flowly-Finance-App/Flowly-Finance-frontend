import 'package:flowly_finance_app/core/utils/json_utils.dart';

class ApplicationResult {
  /// Database id - used to open the application in the tracker.
  final String id;

  /// Human-readable application number.
  final String applicationId;
  final String submittedOn;
  final double requestAmount;
  final int tenureMonths;
  final String status;

  ApplicationResult({
    this.id = '',
    required this.applicationId,
    required this.submittedOn,
    required this.requestAmount,
    required this.tenureMonths,
    required this.status,
  });

  /// [fallbackAmount] / [fallbackTenure] are used when the server's reply does
  /// not repeat them (they come from what the customer just submitted).
  factory ApplicationResult.fromJson(
    Map<String, dynamic> json, {
    double fallbackAmount = 0,
    int fallbackTenure = 0,
  }) {
    final id = toStr(pickFirst(json, const ['_id', 'id']));
    final number = toStr(
      pickFirst(json, const ['applicationNumber', 'applicationId', 'referenceNumber']),
    );
    final created = toDate(
      pickFirst(json, const ['submittedOn', 'createdAt', 'submittedAt']),
    );
    final amount = toDouble(
      pickFirst(json, const ['requestAmount', 'requestedAmount', 'amount', 'loanAmount']),
      fallbackAmount,
    );
    final tenure = toInt(
      pickFirst(json, const ['tenureMonths', 'tenure']),
      fallbackTenure,
    );

    return ApplicationResult(
      id: id,
      applicationId: number.isNotEmpty
          ? number
          : (id.length > 6 ? '#${id.substring(id.length - 6).toUpperCase()}' : (id.isEmpty ? '-' : id)),
      submittedOn: _formatDateTime(created ?? DateTime.now()),
      requestAmount: amount > 0 ? amount : fallbackAmount,
      tenureMonths: tenure > 0 ? tenure : fallbackTenure,
      status: _prettyStatus(toStr(json['status'], 'under_review')),
    );
  }

  static String _formatDateTime(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}, ${two(d.hour)}:${two(d.minute)}';
  }

  static String _prettyStatus(String raw) {
    final words = raw
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}');
    final text = words.join(' ');
    return text.isEmpty ? 'Under Review' : text;
  }
}