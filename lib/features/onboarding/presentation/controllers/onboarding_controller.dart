import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/onboarding_entity.dart';

class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState();

  void updateRegistration({
    required String fullName,
    required String email,
    required String phone,
    String? password,
  }) {
    state = state.copyWith(
      fullName: fullName,
      email: email,
      phone: phone,
      password: password ?? state.password,
    );
  }

  void updatePassword(String password) => state = state.copyWith(password: password);

  void updateOtp(String otp) => state = state.copyWith(otp: otp);

  void updateKyc({
    required String dob,
    required String gender,
    required String address,
    required String idType,
    required String idNumber,
    String? panNumber,
    required String documentUrl,
  }) {
    state = state.copyWith(
      dob: dob,
      gender: gender,
      address: address,
      idType: idType,
      idNumber: idNumber,
      panNumber: panNumber ?? state.panNumber,
      documentUrl: documentUrl,
    );
  }

  void updateMpin(String mpin) => state = state.copyWith(mpin: mpin);

  void reset() => state = const OnboardingState();
}
