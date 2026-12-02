/// A file the customer picked to send with a loan application.
class LoanDocumentUpload {
  final String label;
  final String filePath;

  const LoanDocumentUpload({required this.label, required this.filePath});
}