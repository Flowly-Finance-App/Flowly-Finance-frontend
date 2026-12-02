import 'loan_type.dart';

enum ApplyFieldKind { text, number, dropdown, multiline }

/// One extra question on the "Loan Details" step.
class ApplyField {
  final String key;
  final String label;
  final String hint;
  final ApplyFieldKind kind;
  final List<String> options;
  final bool required;

  const ApplyField({
    required this.key,
    required this.label,
    this.hint = '',
    this.kind = ApplyFieldKind.text,
    this.options = const [],
    this.required = true,
  });
}

/// What the "Loan Details" step asks for, per loan type.
class LoanTypeFormSpec {
  final List<String> purposes;
  final List<ApplyField> fields;

  const LoanTypeFormSpec({required this.purposes, this.fields = const []});
}

/// Documents asked for when the backend product does not list any.
const List<String> kDefaultRequiredDocuments = [
  'Identity Proof (Aadhaar / PAN)',
  'Address Proof',
  'Income Proof (Last 3 Months)',
];

LoanTypeFormSpec formSpecFor(LoanType type) {
  switch (type) {
    case LoanType.personal:
      return const LoanTypeFormSpec(
        purposes: [
          'Medical expenses',
          'Wedding',
          'Travel',
          'Home renovation',
          'Debt consolidation',
          'Other',
        ],
      );
    case LoanType.home:
      return const LoanTypeFormSpec(
        purposes: ['Home purchase', 'Construction', 'Renovation', 'Other'],
      );
    case LoanType.vehicle:
      return const LoanTypeFormSpec(
        purposes: ['New vehicle', 'Used vehicle'],
        fields: [
          ApplyField(
            key: 'vehicleType',
            label: 'Vehicle Type',
            kind: ApplyFieldKind.dropdown,
            options: ['Two-wheeler', 'Car', 'Commercial vehicle'],
          ),
          ApplyField(
            key: 'vehicleModel',
            label: 'Vehicle Make & Model',
            hint: 'e.g. Honda Activa 6G',
          ),
          ApplyField(
            key: 'vehiclePrice',
            label: 'On-road Price',
            hint: 'Enter vehicle price',
            kind: ApplyFieldKind.number,
          ),
        ],
      );
    case LoanType.education:
      return const LoanTypeFormSpec(
        purposes: [
          'Tuition fees',
          'Hostel & living costs',
          'Study abroad',
          'Other',
        ],
        fields: [
          ApplyField(
            key: 'institutionName',
            label: 'Institution Name',
            hint: 'College / university name',
          ),
          ApplyField(
            key: 'courseName',
            label: 'Course Name',
            hint: 'e.g. B.Tech Computer Science',
          ),
          ApplyField(
            key: 'courseDuration',
            label: 'Course Duration',
            kind: ApplyFieldKind.dropdown,
            options: ['1 year', '2 years', '3 years', '4 years', '5+ years'],
          ),
        ],
      );
    case LoanType.business:
      return const LoanTypeFormSpec(
        purposes: [
          'Working capital',
          'Equipment purchase',
          'Business expansion',
          'Inventory',
          'Other',
        ],
        fields: [
          ApplyField(
            key: 'businessName',
            label: 'Business Name',
            hint: 'Enter business name',
          ),
          ApplyField(
            key: 'businessType',
            label: 'Business Type',
            kind: ApplyFieldKind.dropdown,
            options: ['Retail', 'Manufacturing', 'Services', 'Trading', 'Other'],
          ),
          ApplyField(
            key: 'annualTurnover',
            label: 'Annual Turnover',
            hint: 'Enter yearly turnover',
            kind: ApplyFieldKind.number,
          ),
        ],
      );
    case LoanType.emergency:
      return const LoanTypeFormSpec(
        purposes: [
          'Medical emergency',
          'Family emergency',
          'Urgent repair',
          'Travel emergency',
          'Other',
        ],
        fields: [
          ApplyField(
            key: 'emergencyDetails',
            label: 'Briefly describe the emergency',
            hint: 'What do you need the money for?',
            kind: ApplyFieldKind.multiline,
          ),
        ],
      );
  }
}