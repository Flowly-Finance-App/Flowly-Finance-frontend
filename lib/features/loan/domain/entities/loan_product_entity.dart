import '../../../../core/utils/json_utils.dart';
import '../../../apply/domain/entities/loan_type.dart';

/// One loan product from GET /api/loans/products (Personal, Vehicle, ...).
class LoanProductEntity {
  final String id;
  final String name;
  final String description;
  final LoanType? type;
  final double minRate;
  final double maxRate;
  final double minAmount;
  final double maxAmount;
  final int minTenure;
  final int maxTenure;
  final double processingFee;
  final List<String> requiredDocuments;
  final bool isActive;

  const LoanProductEntity({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.minRate,
    required this.maxRate,
    required this.minAmount,
    required this.maxAmount,
    required this.minTenure,
    required this.maxTenure,
    required this.processingFee,
    required this.requiredDocuments,
    required this.isActive,
  });

  bool get hasRate => maxRate > 0;
  bool get hasAmountRange => maxAmount > 0;
  bool get hasTenureRange => maxTenure > 0;

  LoanType get loanType => type ?? LoanType.personal;

  /// "11.99%" or "10.5% - 14%"
  String get rateLabel {
    if (!hasRate) return '-';
    if ((maxRate - minRate).abs() < 0.001) return '${_trim(minRate)}%';
    return '${_trim(minRate)}% - ${_trim(maxRate)}%';
  }

  /// Lowest tenure a customer can pick. When the backend only sends one
  /// (maximum) tenure, the customer can choose anything from 6 months up to it.
  int get effectiveMinTenure {
    if (minTenure > 0 && minTenure < maxTenure) return minTenure;
    return maxTenure >= 6 ? 6 : 1;
  }

  /// "Up to 24 months" or "6 - 60 months"
  String get tenureLabel {
    if (!hasTenureRange) return '-';
    if (minTenure == maxTenure || minTenure <= 0) return 'Up to $maxTenure months';
    return '$minTenure - $maxTenure months';
  }

  /// Amount to preselect in the apply flow / calculator.
  double get suggestedAmount {
    const fallback = 200000.0;
    if (!hasAmountRange) return fallback;
    final low = minAmount > 0 ? minAmount : 0.0;
    if (fallback >= low && fallback <= maxAmount) return fallback;
    // Outside the product's range (e.g. a micro-loan): start in the middle,
    // rounded to the nearest 500.
    final middle = (low + maxAmount) / 2;
    return ((middle / 500).round() * 500).toDouble().clamp(low, maxAmount).toDouble();
  }

  int get suggestedTenure {
    const fallback = 24;
    if (!hasTenureRange) return fallback;
    final low = effectiveMinTenure;
    return fallback.clamp(low, maxTenure < low ? low : maxTenure).toInt();
  }

  /// Indicative rate used when applying (the final rate is set at sanction).
  double get suggestedRate => hasRate ? minRate : 11.99;

  static String _trim(double value) {
    final text = value.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  factory LoanProductEntity.fromJson(Map<String, dynamic> json) {
    final name = toStr(pickFirst(json, const ['name', 'productName', 'title']), 'Loan');

    final rate = _range(
      json,
      singleKeys: const ['interestRate', 'rate', 'roi', 'baseInterestRate'],
      minKeys: const ['minInterestRate', 'minRate', 'interestRateMin'],
      maxKeys: const ['maxInterestRate', 'maxRate', 'interestRateMax'],
      rangeKeys: const ['interestRateRange', 'rateRange'],
    );
    final amount = _range(
      json,
      singleKeys: const [],
      minKeys: const ['minAmount', 'minLoanAmount', 'minimumAmount', 'amountMin'],
      maxKeys: const ['maxAmount', 'maxLoanAmount', 'maximumAmount', 'amountMax'],
      rangeKeys: const ['amountRange', 'loanAmountRange'],
    );
    final tenure = _range(
      json,
      singleKeys: const ['tenureMonths', 'tenure'],
      minKeys: const ['minTenure', 'minTenureMonths', 'minimumTenure', 'tenureMin'],
      maxKeys: const ['maxTenure', 'maxTenureMonths', 'maximumTenure', 'tenureMax'],
      rangeKeys: const ['tenureRange'],
    );

    final typeText = '${toStr(pickFirst(json, const ['loanType', 'type', 'category']))} $name';

    return LoanProductEntity(
      id: toStr(pickFirst(json, const ['_id', 'id'])),
      name: name,
      description: toStr(pickFirst(json, const ['description', 'details', 'summary'])),
      type: loanTypeFromText(typeText),
      minRate: rate.min,
      maxRate: rate.max,
      minAmount: amount.min,
      maxAmount: amount.max,
      minTenure: tenure.min.round(),
      maxTenure: tenure.max.round(),
      processingFee: toDouble(
        pickFirst(json, const ['processingFee', 'processingFeePercent', 'processingFeePercentage']),
      ),
      requiredDocuments: toStringList(
        pickFirst(json, const ['requiredDocuments', 'documentsRequired', 'requiredDocs', 'documents']),
      ),
      isActive: _toBool(pickFirst(json, const ['isActive', 'active']), true),
    );
  }

  static bool _toBool(dynamic value, bool fallback) {
    if (value is bool) return value;
    if (value is String) {
      final v = value.toLowerCase();
      if (v == 'true') return true;
      if (v == 'false') return false;
    }
    return fallback;
  }
}

class _Range {
  final double min;
  final double max;
  const _Range(this.min, this.max);
}

_Range _range(
  Map<String, dynamic> json, {
  required List<String> singleKeys,
  required List<String> minKeys,
  required List<String> maxKeys,
  required List<String> rangeKeys,
}) {
  // {min: .., max: ..} object under a range key, or under a single key.
  for (final key in [...rangeKeys, ...singleKeys]) {
    final value = json[key];
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final lo = toDouble(pickFirst(map, const ['min', 'from', 'minimum']));
      final hi = toDouble(pickFirst(map, const ['max', 'to', 'maximum']));
      if (hi > 0 || lo > 0) return _Range(lo, hi > 0 ? hi : lo);
    }
  }

  final lo = toDouble(pickFirst(json, minKeys));
  final hi = toDouble(pickFirst(json, maxKeys));
  if (lo > 0 || hi > 0) return _Range(lo, hi > 0 ? hi : lo);

  final single = toDouble(pickFirst(json, singleKeys));
  return _Range(single, single);
}

/// Maps free text ("Personal Loan", "Two Wheeler / Vehicle") to a [LoanType].
LoanType? loanTypeFromText(String text) {
  final t = text.toLowerCase();
  if (t.contains('emergency') || t.contains('micro')) return LoanType.emergency;
  if (t.contains('personal')) return LoanType.personal;
  if (t.contains('vehicle') || t.contains('auto') || t.contains('car') ||
      t.contains('bike') || t.contains('two wheeler') || t.contains('two-wheeler')) {
    return LoanType.vehicle;
  }
  if (t.contains('business') || t.contains('msme') || t.contains('working capital')) {
    return LoanType.business;
  }
  if (t.contains('home') || t.contains('housing') || t.contains('mortgage')) {
    return LoanType.home;
  }
  if (t.contains('education') || t.contains('student')) return LoanType.education;
  return null;
}