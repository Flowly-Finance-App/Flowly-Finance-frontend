import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/kyc_form_provider.dart';
import 'document_upload_screen.dart';

/// Basic identity details screen. Keep navigation consistent with the KYC flow.
class IdentityVerificationScreen extends ConsumerStatefulWidget {
  const IdentityVerificationScreen({super.key});
  @override
  ConsumerState<IdentityVerificationScreen> createState() => _IdentityVerificationScreenState();
}

class _IdentityVerificationScreenState extends ConsumerState<IdentityVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _dob, _mobile, _email, _city, _address;
  String _gender = 'Prefer not to say';
  @override
  void initState() {
    super.initState();
    final s = ref.read(kycFormProvider);
    _name = TextEditingController(text: s.name);
    _dob = TextEditingController(text: s.dob);
    _mobile = TextEditingController(text: s.mobile);
    _email = TextEditingController(text: s.email);
    _city = TextEditingController(text: s.city);
    _address = TextEditingController(text: s.address);
    if (s.gender.isNotEmpty) _gender = s.gender;
  }
  @override
  void dispose() {
    _name.dispose();
    _dob.dispose();
    _mobile.dispose();
    _email.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }
  Widget _field(String label, TextEditingController c, {TextInputType keyboard = TextInputType.text, String? Function(String?)? validator}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: validator,
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Identity Verification')),
    body: SafeArea(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Enter your personal details to continue KYC.', style: TextStyle(fontSize: 15)),
            const SizedBox(height: 20),
            _field('Full name', _name, validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your full name' : null),
            _field('Date of birth (DD/MM/YYYY)', _dob, validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your date of birth' : null),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
              items: const ['Female', 'Male', 'Other', 'Prefer not to say'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _gender = v);
              },
            ),
            const SizedBox(height: 14),
            _field('Mobile number', _mobile, keyboard: TextInputType.phone, validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter mobile number' : null),
            _field('Email', _email, keyboard: TextInputType.emailAddress, validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null),
            _field('City', _city, validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter city' : null),
            _field('Address', _address, validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter address' : null),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                if (!_formKey.currentState!.validate()) return;
                ref.read(kycFormProvider.notifier).saveDetails(
                  name: _name.text.trim(),
                  dob: _dob.text.trim(),
                  gender: _gender,
                  mobile: _mobile.text.trim(),
                  email: _email.text.trim(),
                  city: _city.text.trim(),
                  address: _address.text.trim(),
                );
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DocumentUploadScreen()));
              },
              child: const Text('Continue to Documents'),
            ),
          ],
        ),
      ),
    ),
  );
}
