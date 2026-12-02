import 'package:flowly_finance_app/core/utils/json_utils.dart';

const List<String> _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];

/// One statement from GET /statements/my-statements.
class StatementEntity {
  final String id;
  final String title;
  final int? month;
  final int? year;
  final DateTime? createdAt;
  final DateTime? periodStart;
  final DateTime? periodEnd;

  const StatementEntity({
    required this.id,
    required this.title,
    required this.month,
    required this.year,
    required this.createdAt,
    required this.periodStart,
    required this.periodEnd,
  });

  /// "November 2026" (or the title the backend gave).
  String get label {
    if (title.isNotEmpty) return title;
    final m = month;
    final y = year;
    if (m != null && y != null && m >= 1 && m <= 12) return '${_monthNames[m - 1]} $y';
    if (periodStart != null && periodEnd != null) {
      return '${formatDate(periodStart)} - ${formatDate(periodEnd)}';
    }
    if (createdAt != null) return 'Statement ${formatDate(createdAt)}';
    return 'Statement';
  }

  /// "Generated on 01 Dec 2026", or the period when the dates are known.
  String get subtitle {
    if (periodStart != null && periodEnd != null) {
      return '${formatDate(periodStart)} - ${formatDate(periodEnd)}';
    }
    if (createdAt != null) return 'Generated on ${formatDate(createdAt)}';
    return '';
  }

  /// Query / body parameters that tell the backend WHICH statement. The id
  /// goes under both names such an API usually reads; month and year are sent
  /// when known. (Built only here, so a different name is a one-line change.)
  Map<String, dynamic> get params => {
        if (id.isNotEmpty) ...{'id': id, 'statementId': id},
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        'format': 'pdf',
      };

  static int? _int(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static int? _monthFrom(dynamic value) {
    final number = _int(value);
    if (number != null) return number;
    if (value is String) {
      final text = value.trim().toLowerCase();
      if (text.length >= 3) {
        for (var i = 0; i < _monthNames.length; i++) {
          if (_monthNames[i].toLowerCase().startsWith(text.substring(0, 3))) return i + 1;
        }
      }
    }
    return null;
  }

  factory StatementEntity.fromJson(Map<String, dynamic> json) {
    var month = _monthFrom(pickFirst(json, const ['month', 'statementMonth']));
    var year = _int(pickFirst(json, const ['year', 'statementYear']));

    // "2026-11" or "November 2026" in a single field.
    final period = toStr(pickFirst(json, const ['period', 'monthYear', 'statementPeriod']));
    if ((month == null || year == null) && period.isNotEmpty) {
      final iso = RegExp(r'^(\d{4})-(\d{1,2})').firstMatch(period);
      final named = RegExp(r'([A-Za-z]{3,})\D+(\d{4})').firstMatch(period);
      if (iso != null) {
        year ??= int.tryParse(iso.group(1)!);
        month ??= int.tryParse(iso.group(2)!);
      } else if (named != null) {
        month ??= _monthFrom(named.group(1));
        year ??= int.tryParse(named.group(2)!);
      }
    }

    final start = toDate(pickFirst(json, const ['periodStart', 'startDate', 'fromDate', 'from']));
    final end = toDate(pickFirst(json, const ['periodEnd', 'endDate', 'toDate', 'to']));
    if ((month == null || year == null) && start != null) {
      month ??= start.month;
      year ??= start.year;
    }

    return StatementEntity(
      id: toStr(pickFirst(json, const ['_id', 'id', 'statementId'])),
      title: toStr(pickFirst(json, const ['title', 'name', 'label'])),
      month: month,
      year: year,
      createdAt: toDate(pickFirst(json, const ['createdAt', 'generatedAt', 'date'])),
      periodStart: start,
      periodEnd: end,
    );
  }
}