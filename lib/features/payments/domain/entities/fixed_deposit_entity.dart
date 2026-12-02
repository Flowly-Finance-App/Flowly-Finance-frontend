import 'dart:math' as math;
import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// An FD scheme from GET /api/deposits/fd/schemes.
class FdSchemeEntity {
  final String id;
  final String name;
  final String description;
  final double interestRate;
  final double minAmount;
  final double maxAmount;
  final int minTenureMonths;
  final int maxTenureMonths;

  /// Fixed tenures (in months) when the scheme lists them; empty = any
  /// tenure between [minTenureMonths] and [maxTenureMonths].
  final List<int> tenureOptions;
  final bool isActive;

  const FdSchemeEntity({
    required this.id,
    required this.name,
    required this.interestRate,
    this.description = '',
    this.minAmount = 0,
    this.maxAmount = 0,
    this.minTenureMonths = 6,
    this.maxTenureMonths = 60,
    this.tenureOptions = const [],
    this.isActive = true,
  });

  factory FdSchemeEntity.fromJson(Map<String, dynamic> json) {
    final rawOptions = pickFirst(
      json,
      const ['tenureOptions', 'tenures', 'tenureMonthsOptions'],
    );
    final options = <int>[];
    if (rawOptions is List) {
      for (final item in rawOptions) {
        final months = toInt(
          item is Map
              ? pickFirst(
                  Map<String, dynamic>.from(item),
                  const ['months', 'tenureMonths', 'value'],
                )
              : item,
        );
        if (months > 0 && !options.contains(months)) options.add(months);
      }
      options.sort();
    }

    final minT = toInt(
      pickFirst(json, const [
        'minTenureMonths',
        'minTenure',
        'minTenureInMonths',
        'minMonths',
      ]),
      options.isNotEmpty ? options.first : 6,
    );
    final maxT = toInt(
      pickFirst(json, const [
        'maxTenureMonths',
        'maxTenure',
        'maxTenureInMonths',
        'maxMonths',
      ]),
      options.isNotEmpty ? options.last : 60,
    );

    final status = toStr(json['status']).toLowerCase();

    return FdSchemeEntity(
      id: toStr(pickFirst(json, const ['id', '_id'])),
      name: toStr(
        pickFirst(json, const ['name', 'schemeName', 'title']),
        'Fixed Deposit',
      ),
      description: toStr(json['description']),
      interestRate: toDouble(
        pickFirst(json, const ['interestRate', 'rate', 'roi', 'annualRate']),
      ),
      minAmount: toDouble(pickFirst(
        json,
        const ['minAmount', 'minDeposit', 'minimumAmount', 'minPrincipal'],
      )),
      maxAmount: toDouble(pickFirst(
        json,
        const ['maxAmount', 'maxDeposit', 'maximumAmount', 'maxPrincipal'],
      )),
      minTenureMonths: minT,
      maxTenureMonths: math.max(maxT, minT),
      tenureOptions: options,
      isActive: json['isActive'] != false && status != 'inactive',
    );
  }
}

/// Result of POST /api/deposits/fd/calculate (a preview, nothing is created).
class FdCalculationEntity {
  final double principal;
  final double interestRate;
  final int tenureMonths;
  final double interestEarned;
  final double maturityAmount;
  final DateTime? maturityDate;

  const FdCalculationEntity({
    required this.principal,
    required this.interestRate,
    required this.tenureMonths,
    required this.interestEarned,
    required this.maturityAmount,
    this.maturityDate,
  });

  factory FdCalculationEntity.fromJson(
    Map<String, dynamic> json, {
    required double principal,
    required int tenureMonths,
  }) {
    final maturity = toDouble(pickFirst(json, const [
      'maturityAmount',
      'maturityValue',
      'totalAmount',
      'maturity',
    ]));
    var interest = toDouble(pickFirst(json, const [
      'interestEarned',
      'interestAmount',
      'totalInterest',
      'interest',
    ]));
    if (interest == 0 && maturity > principal) interest = maturity - principal;

    return FdCalculationEntity(
      principal: toDouble(
        pickFirst(json, const ['principal', 'amount']),
        principal,
      ),
      interestRate: toDouble(
        pickFirst(json, const ['interestRate', 'rate', 'roi']),
      ),
      tenureMonths: toInt(
        pickFirst(json, const ['tenureMonths', 'tenure']),
        tenureMonths,
      ),
      interestEarned: interest,
      maturityAmount: maturity > 0 ? maturity : principal + interest,
      maturityDate: toDate(pickFirst(json, const ['maturityDate'])),
    );
  }
}

/// How an FD is doing, from the customer's point of view.
enum FdKind { active, pending, needsInfo, rejected, closed }

/// One of the customer's FDs from GET /api/deposits/my-deposits.
class FixedDepositEntity {
  final String id;
  final String schemeName;
  final double principal;
  final double interestRate;
  final int tenureMonths;
  final double maturityAmount;
  final DateTime? startDate;
  final DateTime? maturityDate;
  final String status;

  /// What the reviewer asked the customer to send (when more info is needed).
  final String infoNote;

  const FixedDepositEntity({
    required this.id,
    required this.schemeName,
    required this.principal,
    required this.interestRate,
    required this.tenureMonths,
    required this.maturityAmount,
    required this.status,
    this.startDate,
    this.maturityDate,
    this.infoNote = '',
  });

  FdKind get kind {
    final s = status.toLowerCase();
    if (s.contains('info')) return FdKind.needsInfo;
    if (s.contains('reject') || s.contains('declin')) return FdKind.rejected;
    if (s.contains('clos') ||
        s.contains('matur') ||
        s.contains('complet') ||
        s.contains('withdraw')) {
      return FdKind.closed;
    }
    if (s.contains('pend') ||
        s.contains('review') ||
        s.contains('submit') ||
        s.contains('await') ||
        s.contains('process')) {
      return FdKind.pending;
    }
    return FdKind.active;
  }

  bool get isActive => kind == FdKind.active;
  bool get canClose => kind == FdKind.active;
  bool get canSubmitInfo => kind == FdKind.needsInfo;

  String get kindLabel {
    switch (kind) {
      case FdKind.active:
        return 'Active';
      case FdKind.pending:
        return 'Under review';
      case FdKind.needsInfo:
        return 'Action needed';
      case FdKind.rejected:
        return 'Rejected';
      case FdKind.closed:
        return 'Closed';
    }
  }

  factory FixedDepositEntity.fromJson(Map<String, dynamic> json) {
    final schemeRaw = pickFirst(json, const ['scheme', 'fdScheme']);
    var schemeName = '';
    if (schemeRaw is Map) {
      schemeName = toStr(pickFirst(
        Map<String, dynamic>.from(schemeRaw),
        const ['name', 'schemeName', 'title'],
      ));
    }
    if (schemeName.isEmpty) {
      schemeName = toStr(pickFirst(json, const ['schemeName', 'name']));
    }
    if (schemeName.isEmpty) schemeName = 'Fixed Deposit';

    final principal = toDouble(pickFirst(
      json,
      const ['principal', 'principalAmount', 'amount', 'depositAmount'],
    ));

    return FixedDepositEntity(
      id: toStr(pickFirst(json, const ['id', '_id'])),
      schemeName: schemeName,
      principal: principal,
      interestRate: toDouble(
        pickFirst(json, const ['interestRate', 'rate', 'roi']),
      ),
      tenureMonths: toInt(
        pickFirst(json, const ['tenureMonths', 'tenure', 'months']),
      ),
      maturityAmount: toDouble(pickFirst(json, const [
        'maturityAmount',
        'maturityValue',
        'expectedMaturityAmount',
      ])),
      status: toStr(pickFirst(json, const ['status', 'fdStatus']), 'active'),
      startDate: toDate(
        pickFirst(json, const ['startDate', 'openedAt', 'createdAt']),
      ),
      maturityDate: toDate(pickFirst(json, const ['maturityDate'])),
      infoNote: toStr(pickFirst(json, const [
        'infoRequest',
        'infoRequestMessage',
        'requestedInfo',
        'additionalInfoRequested',
        'reviewNotes',
        'remarks',
      ])),
    );
  }
}