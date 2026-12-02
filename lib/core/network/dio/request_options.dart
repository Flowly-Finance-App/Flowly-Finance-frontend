import 'package:dio/dio.dart';

/// Options for requests that MOVE MONEY or change an account (pay EMI,
/// withdraw, open/close FD, create a payment).
///
/// The shared Dio client replays a failed request against other server
/// addresses. That is fine for reading data, but a payment that timed out may
/// already have been processed, so replaying it could charge twice. This marks
/// the request as "never replay".
Options noReplayOptions() => Options(extra: const {'retried_fallback': true});