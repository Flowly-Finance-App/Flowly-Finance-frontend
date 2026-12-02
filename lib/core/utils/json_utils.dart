import 'package:intl/intl.dart';

/// Tolerant JSON helpers. The backend uses slightly different field names in
/// different endpoints, so every parser looks up a list of aliases and never
/// hard-casts (`as int` on a null is what crashed My Loans earlier).

dynamic pickFirst(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value != null) return value;
  }
  return null;
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

double toDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  final text = value?.toString().replaceAll(',', '').trim() ?? '';
  return double.tryParse(text) ?? fallback;
}

int toInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  final text = value?.toString().trim() ?? '';
  return int.tryParse(text) ?? double.tryParse(text)?.toInt() ?? fallback;
}

String toStr(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

DateTime? toDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

/// Finds a list in `data` itself, under one of [keys], or one level deeper.
List<dynamic> extractList(dynamic data, List<String> keys) {
  if (data is List) return data;
  if (data is Map) {
    for (final key in keys) {
      final value = data[key];
      if (value is List) return value;
    }
    for (final value in data.values) {
      if (value is Map) {
        for (final key in keys) {
          final nested = value[key];
          if (nested is List) return nested;
        }
      }
    }
  }
  return const [];
}

/// Converts a list of strings / maps ({name|label|type|url|path|fileName}) to
/// a clean list of non-empty strings.
List<String> toStringList(dynamic value) {
  if (value is! List) return const [];
  final result = <String>[];
  for (final item in value) {
    String text = '';
    if (item is Map) {
      text = toStr(pickFirst(
        Map<String, dynamic>.from(item),
        const ['name', 'label', 'type', 'documentType', 'fileName', 'url', 'path'],
      ));
    } else if (item != null) {
      text = item.toString();
    }
    if (text.trim().isNotEmpty) result.add(text.trim());
  }
  return result;
}

String formatInr(num value, {int decimals = 0}) {
  return NumberFormat.currency(
    locale: 'en_IN',
    symbol: '\u20B9',
    decimalDigits: decimals,
  ).format(value);
}

String formatDate(DateTime? date) {
  if (date == null) return '-';
  return DateFormat('dd MMM yyyy').format(date);
}