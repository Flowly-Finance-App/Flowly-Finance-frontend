import '../entities/emi_installment_entity.dart';
import '../entities/loan_application_entity.dart';
import '../entities/loan_document_upload.dart';
import '../entities/repayment_record_entity.dart';

/// Structured outcome of a balance or card EMI repayment.
class LoanRepaymentOutcome {
  final String message;
  final String receiptNumber;
  final String transactionId;
  final double amountPaid;
  final String paymentMethod;
  final String cardBrand;
  final String cardLast4;
  final bool loanClosed;
  final double? accountBalance;

  const LoanRepaymentOutcome({
    required this.message,
    this.receiptNumber = '',
    this.transactionId = '',
    this.amountPaid = 0,
    this.paymentMethod = '',
    this.cardBrand = '',
    this.cardLast4 = '',
    this.loanClosed = false,
    this.accountBalance,
  });
}

/// Combined schedule & loan metadata returned by GET /repayments/schedule/:loanId.
class LoanScheduleDetails {
  final List<EmiInstallmentEntity> schedule;
  final NocCertificateEntity nocCertificate;
  final String interestType;
  final String status;

  const LoanScheduleDetails({
    required this.schedule,
    this.nocCertificate = const NocCertificateEntity(),
    this.interestType = 'diminishing',
    this.status = '',
  });
}

/// Customer-side loan management: applications, sanction/e-sign, repayments, NOC.
abstract class LoanManagementRepository {
  Future<List<LoanApplicationEntity>> fetchMyApplications();

  Future<String> acceptSanction(String applicationId);

  Future<String> esign({
    required String applicationId,
    required String signatureHash,
  });

  Future<String> uploadDocuments({
    required String applicationId,
    required List<LoanDocumentUpload> files,
    required bool isResubmission,
  });

  Future<List<EmiInstallmentEntity>> fetchSchedule(String loanId);

  Future<LoanScheduleDetails> fetchScheduleDetails(String loanId);

  Future<List<RepaymentRecordEntity>> fetchHistory(String loanId);

  Future<LoanRepaymentOutcome> payInstallmentFromBalance({
    required String loanId,
    required int installmentNo,
  });

  Future<LoanRepaymentOutcome> payAllDuesFromBalance(String loanId);

  Future<NocCertificateEntity> fetchNocDetails(String loanId);

  Future<String> applyForNoc(String loanId, {String? requestNote});

  Future<String> downloadNocPdf(String loanId, {String? certificateNumber});
}