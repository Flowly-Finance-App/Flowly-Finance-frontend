import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// The response may be flat, wrapped in `data`, or hold nested objects, so
/// lookups also search one level of nesting (the top level wins).
Map<String, dynamic> flattenOneLevel(Map<String, dynamic> json) {
  final lookup = <String, dynamic>{...json};
  for (final value in json.values) {
    if (value is Map) {
      asMap(value).forEach((k, v) => lookup.putIfAbsent(k, () => v));
    }
  }
  return lookup;
}

/// The receipt number ("FLWTR...") of a transfer response, '' when absent.
String receiptFrom(Map<String, dynamic> json) {
  final lookup = flattenOneLevel(json);
  return toStr(pickFirst(lookup, const [
    'receiptNumber', 'receiptNo', 'receipt', 'transactionReceipt', 'transactionId',
  ]));
}