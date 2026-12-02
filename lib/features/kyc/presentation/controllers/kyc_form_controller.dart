import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_entity.dart';

class KycFormController extends Notifier<KycFormState> {
  @override
  KycFormState build() => const KycFormState();

  void updateName(String value) => state = state.copyWith(name: value);   
  void updateDob(String value) => state = state.copyWith(dob: value);
  void updateGender(String value) => state = state.copyWith(gender: value);
  void updateMobile(String value) => state = state.copyWith(mobile: value);
  void updateEmail(String value) => state = state.copyWith(email: value);
  void updateCity(String value) => state = state.copyWith(city: value);
  void updateAddress(String value) => state = state.copyWith(address: value);
  void updateIdNumber(String value) => state = state.copyWith(idNumber: value);
  void updatePanNumber(String value) => state = state.copyWith(panNumber: value);

  /// Saves the "Personal Details" step. ID / PAN numbers (entered on the
  /// document step) are kept if they were already filled in.
  void saveDetails({
    required String name,
    required String dob,
    required String gender,
    required String mobile,
    required String email,
    required String city,
    required String address,
  }) {
    state = KycFormState(
      name: name,
      dob: dob,
      gender: gender,
      mobile: mobile,
      email: email,
      city: city,
      address: address,
      idNumber: state.idNumber,
      panNumber: state.panNumber,
    );  
  }
}
