import '../../../../core/utils/json_utils.dart';

/// Where a loan application is in its life-cycle (customer's point of view).
///
/// NOTE: the mapping from backend status strings to these stages lives in
/// [loanStageFromStatus] ONLY. If the backend uses a status string that is not
/// listed there, add it to the matching set.
enum LoanStage {
  underReview,
  documentsRequired,
  approved,
  sanctioned,
  awaitingEsign,
  awaitingDisbursal,
  active,
  closed,
  rejected,
  cancelled,
}

/// No Due Certificate (NOC) status for a closed loan.
enum NocStatus { notRequested, requested, approved, rejected }

NocStatus nocStatusFromString(String raw) {
  switch (raw.toLowerCase().trim()) {
    case 'requested':
    case 'pending':
      return NocStatus.requested;
    case 'approved':
    case 'issued':
      return NocStatus.approved;
    case 'rejected':
    case 'declined':
      return NocStatus.rejected;
    default:
      return NocStatus.notRequested;
  }
}

class NocCertificateEntity {
  final NocStatus status;
  final String certificateNumber;
  final String customerName;
  final double loanAmount;
  final DateTime? fullyPaidAt;
  final DateTime? requestedAt;
  final String requestNote;
  final DateTime? approvedAt;
  final String approvedByName;
  final String adminRemarks;
  final DateTime? rejectedAt;
  final String rejectionReason;
  final String downloadUrl;

  const NocCertificateEntity({
    this.status = NocStatus.notRequested,
    this.certificateNumber = '',
    this.customerName = '',
    this.loanAmount = 0,
    this.fullyPaidAt,
    this.requestedAt,
    this.requestNote = '',
    this.approvedAt,
    this.approvedByName = '',
    this.adminRemarks = '',
    this.rejectedAt,
    this.rejectionReason = '',
    this.downloadUrl = '',
  });

  bool get isApproved => status == NocStatus.approved;
  bool get isRequested => status == NocStatus.requested;
  bool get isRejected => status == NocStatus.rejected;
  bool get canApply => status == NocStatus.notRequested || status == NocStatus.rejected;

  factory NocCertificateEntity.fromJson(Map<String, dynamic> json) {
    final rawStatus = toStr(json['status']);
    final certNo = toStr(json['certificateNumber']);
    final resolvedStatus = rawStatus.isNotEmpty
        ? nocStatusFromString(rawStatus)
        : (certNo.isNotEmpty ? NocStatus.approved : NocStatus.notRequested);

    final approvedBy = json['approvedBy'];
    final approvedByMap = approvedBy is Map ? Map<String, dynamic>.from(approvedBy) : null;

    return NocCertificateEntity(
      status: resolvedStatus,
      certificateNumber: certNo,
      customerName: toStr(json['customerName']),
      loanAmount: toDouble(json['loanAmount']),
      fullyPaidAt: toDate(json['fullyPaidAt']),
      requestedAt: toDate(json['requestedAt']),
      requestNote: toStr(json['requestNote']),
      approvedAt: toDate(json['approvedAt'] ?? json['generatedAt']),
      approvedByName: toStr(
        json['approvedByName'],
        approvedByMap != null ? toStr(approvedByMap['name']) : '',
      ),
      adminRemarks: toStr(json['adminRemarks']),
      rejectedAt: toDate(json['rejectedAt']),
      rejectionReason: toStr(json['rejectionReason']),
      downloadUrl: toStr(json['downloadUrl']),
    );
  }
}

const _underReview = {
  'submitted', 'applied', 'pending', 'under_review', 'in_review', 'review',
  'processing', 'verification', 'worker_review', 'assigned', 'reviewed',
};
const _documentsRequired = {
  'documents_required', 'document_required', 'docs_required', 'more_info',
  'info_required', 'more_info_required', 'documents_requested',
  'resubmit_documents', 'resubmission_required', 'additional_documents',
  'document_pending', 'documents_pending',
};
// "approved" = the lender approved the application but has NOT issued the
// sanction letter yet. The backend refuses "accept sanction" in this status
// (it says: Cannot accept sanction letter when status is approved).
const _approved = {
  'approved', 'sanction_pending', 'awaiting_sanction', 'pending_sanction',
};
const _sanctioned = {
  'sanctioned', 'sanction_issued', 'sanction_letter_issued',
  'sanction_sent', 'offer_made',
};
const _awaitingEsign = {
  'sanction_accepted', 'accepted', 'esign_pending', 'awaiting_esign',
  'agreement_pending', 'pending_esign',
};
const _awaitingDisbursal = {
  'esigned', 'e_signed', 'signed', 'agreement_signed', 'ready_for_disbursal',
  'ready_to_disburse', 'disbursal_pending', 'disbursement_pending',
};
const _active = {
  'disbursed', 'active', 'ongoing', 'running', 'repayment', 'in_repayment',
  'repaying', 'overdue', 'npa',
};
const _closed = {
  'closed', 'completed', 'paid', 'paid_off', 'fully_paid', 'foreclosed',
  'settled', 'noc_issued',
};
const _rejected = {'rejected', 'declined', 'denied'};
const _cancelled = {'cancelled', 'canceled', 'withdrawn', 'expired'};

LoanStage loanStageFromStatus(String raw) {
  final s = raw.toLowerCase().trim().replaceAll(RegExp(r'[\s\-]+'), '_');
  if (_rejected.contains(s)) return LoanStage.rejected;
  if (_cancelled.contains(s)) return LoanStage.cancelled;
  if (_closed.contains(s)) return LoanStage.closed;
  if (_active.contains(s)) return LoanStage.active;
  if (_awaitingDisbursal.contains(s)) return LoanStage.awaitingDisbursal;
  if (_awaitingEsign.contains(s)) return LoanStage.awaitingEsign;
  if (_approved.contains(s)) return LoanStage.approved;
  if (_sanctioned.contains(s)) return LoanStage.sanctioned;
  if (_documentsRequired.contains(s)) return LoanStage.documentsRequired;
  if (_underReview.contains(s)) return LoanStage.underReview;
  return LoanStage.underReview;
}

extension LoanStageLabel on LoanStage {
  String get label {
    switch (this) {
      case LoanStage.underReview:
        return 'Under Review';
      case LoanStage.documentsRequired:
        return 'Documents Required';
      case LoanStage.approved:
        return 'Approved';
      case LoanStage.sanctioned:
        return 'Sanctioned';
      case LoanStage.awaitingEsign:
        return 'E-Sign Pending';
      case LoanStage.awaitingDisbursal:
        return 'Awaiting Disbursal';
      case LoanStage.active:
        return 'Active';
      case LoanStage.closed:
        return 'Closed';
      case LoanStage.rejected:
        return 'Rejected';
      case LoanStage.cancelled:
        return 'Cancelled';
    }
  }
}

class LoanApplicationEntity {
  final String id;
  final String applicationNumber;
  final String productName;
  final String status;
  final LoanStage stage;
  final double requestedAmount;
  final double sanctionedAmount;
  final double interestRate;
  final String interestType;
  final int tenureMonths;
  final double emiAmount;
  final double outstandingAmount;
  final int installmentsPaid;
  final int overdueInstallments;
  final DateTime? appliedOn;
  final DateTime? nextDueDate;
  final String remarks;
  final List<String> requestedDocuments;
  final List<String> documents;
  final NocCertificateEntity nocCertificate;

  const LoanApplicationEntity({
    required this.id,
    required this.applicationNumber,
    required this.productName,
    required this.status,
    required this.stage,
    required this.requestedAmount,
    required this.sanctionedAmount,
    required this.interestRate,
    this.interestType = 'diminishing',
    required this.tenureMonths,
    required this.emiAmount,
    required this.outstandingAmount,
    required this.installmentsPaid,
    this.overdueInstallments = 0,
    required this.appliedOn,
    required this.nextDueDate,
    required this.remarks,
    required this.requestedDocuments,
    required this.documents,
    this.nocCertificate = const NocCertificateEntity(),
  });

  /// Amount the loan is actually for: sanctioned if known, else requested.
  double get principal => sanctionedAmount > 0 ? sanctionedAmount : requestedAmount;

  bool get isFlatInterest => interestType.toLowerCase().trim() == 'flat';
  bool get isActive => stage == LoanStage.active;
  bool get isClosed => stage == LoanStage.closed;
  bool get isInProgress =>
      stage == LoanStage.underReview ||
      stage == LoanStage.documentsRequired ||
      stage == LoanStage.approved ||
      stage == LoanStage.sanctioned ||
      stage == LoanStage.awaitingEsign ||
      stage == LoanStage.awaitingDisbursal;
  bool get canAcceptSanction => stage == LoanStage.sanctioned;
  bool get canEsign => stage == LoanStage.awaitingEsign;
  bool get canUploadDocuments => stage == LoanStage.documentsRequired;

  factory LoanApplicationEntity.fromJson(Map<String, dynamic> json) {
    final sanction = asMap(
      json['sanction'] ?? json['sanctionDetails'] ?? json['sanctionLetter'],
    );
    final nocMap = asMap(json['nocCertificate']);

    final id = toStr(pickFirst(json, const ['_id', 'id', 'applicationId', 'loanId']));
    final status = toStr(
      pickFirst(json, const ['status', 'applicationStatus']),
      'submitted',
    );

    // product can be a plain string or an object {name: ...}
    final productRaw = pickFirst(json, const ['productName', 'loanType', 'product']);
    final productName = productRaw is Map
        ? toStr(pickFirst(Map<String, dynamic>.from(productRaw), const ['name', 'title']), 'Loan')
        : toStr(productRaw, 'Loan');

    final number = toStr(
      pickFirst(json, const ['applicationNumber', 'applicationNo', 'referenceNumber', 'loanNumber']),
    );

    return LoanApplicationEntity(
      id: id,
      applicationNumber: number.isNotEmpty
          ? number
          : (id.length > 6 ? '#${id.substring(id.length - 6).toUpperCase()}' : '#$id'),
      productName: productName,
      status: status,
      stage: loanStageFromStatus(status),
      requestedAmount: toDouble(
        pickFirst(json, const ['requestedAmount', 'requestAmount', 'amount', 'loanAmount', 'principal']),
      ),
      sanctionedAmount: toDouble(
        pickFirst(json, const ['sanctionedAmount', 'approvedAmount', 'sanctionAmount']) ??
            pickFirst(sanction, const ['amount', 'sanctionedAmount', 'approvedAmount']),
      ),
      interestRate: toDouble(
        pickFirst(json, const ['interestRate', 'rate', 'roi']) ??
            pickFirst(sanction, const ['interestRate', 'rate', 'roi']),
      ),
      interestType: toStr(
        pickFirst(json, const ['interestType']) ??
            pickFirst(sanction, const ['sanctionedInterestType', 'interestType']),
        'diminishing',
      ),
      tenureMonths: toInt(
        pickFirst(json, const ['tenureMonths', 'tenure', 'approvedTenure']) ??
            pickFirst(sanction, const ['sanctionedTenureMonths', 'tenureMonths', 'tenure']),
      ),
      emiAmount: toDouble(
        pickFirst(json, const ['emiAmount', 'emi', 'monthlyEMI', 'monthlyEmi']) ??
            pickFirst(sanction, const ['sanctionedEmi', 'emiAmount', 'emi', 'monthlyEMI', 'monthlyEmi']),
      ),
      outstandingAmount: toDouble(
        pickFirst(json, const ['outstandingAmount', 'outstanding', 'outstandingPrincipal']),
      ),
      installmentsPaid: toInt(
        pickFirst(json, const ['paidInstallments', 'installmentsPaid', 'emisPaid', 'monthsPaid']),
      ),
      overdueInstallments: toInt(json['overdueInstallments']),
      appliedOn: toDate(
        pickFirst(json, const ['createdAt', 'submittedOn', 'appliedOn', 'appliedAt']),
      ),
      nextDueDate: toDate(pickFirst(json, const ['nextDueDate', 'nextEmiDate'])),
      remarks: toStr(
        pickFirst(json, const [
          'rejectionReason', 'infoRequestMessage', 'requestedInfo', 'remarks',
          'reviewNotes', 'workerRemarks', 'message',
        ]),
      ),
      requestedDocuments: toStringList(
        pickFirst(json, const ['requestedDocuments', 'documentsRequired', 'missingDocuments']),
      ),
      documents: toStringList(
        pickFirst(json, const ['documents', 'documentUrls', 'uploadedDocuments']),
      ),
      nocCertificate: nocMap.isEmpty
          ? const NocCertificateEntity()
          : NocCertificateEntity.fromJson(nocMap),
    );
  }
}