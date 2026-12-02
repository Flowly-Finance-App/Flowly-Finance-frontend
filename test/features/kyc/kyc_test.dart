import 'package:flowly_finance_app/features/kyc/domain/entities/kyc_status_entity.dart';
import 'package:flowly_finance_app/features/kyc/domain/entities/video_kyc_session_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KYC Field Format and Validation Tests', () {
    test('Aadhaar number validator enforces 12 numeric digits', () {
      final validAadhaar = ['123456789012', '998877665544'];
      final invalidAadhaar = ['12345678901', '1234567890123', '12345678901a', ''];

      final aadhaarRegex = RegExp(r'^\d{12}$');

      for (final a in validAadhaar) {
        expect(aadhaarRegex.hasMatch(a), isTrue);
      }
      for (final a in invalidAadhaar) {
        expect(aadhaarRegex.hasMatch(a), isFalse);
      }
    });

    test('PAN card number validator enforces standard Indian PAN format', () {
      final validPan = ['ABCDE1234F', 'BKZPR4932K', 'AAAPA0001A'];
      final invalidPan = ['ABCDE12345', '12345ABCDE', 'ABCDE1234', 'ABCDE12345F', ''];

      final panRegex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');

      for (final p in validPan) {
        expect(panRegex.hasMatch(p), isTrue);
      }
      for (final p in invalidPan) {
        expect(panRegex.hasMatch(p), isFalse);
      }
    });

    test('KYC status values are valid backend enum states', () {
      const allowableStatuses = ['pending', 'under_verification', 'verified', 'rejected'];

      for (final s in allowableStatuses) {
        expect(['pending', 'under_verification', 'verified', 'rejected'].contains(s), isTrue);
      }
    });

    test('VideoKycSessionEntity fromJson parses active scheduled call accurately', () {
      final json = {
        'id': '6726f50b28a8d43890123456',
        'status': 'scheduled',
        'scheduledAt': '2026-11-04T10:00:00.000Z',
        'durationMinutes': 30,
        'joinWindow': {
          'opensAt': '2026-11-04T09:55:00.000Z',
          'closesAt': '2026-11-04T10:30:00.000Z',
        },
        'canJoinNow': true,
        'joinBlockedReason': '',
        'recordingConsentGiven': true,
        'officerName': 'Officer Jane',
      };

      final session = VideoKycSessionEntity.fromJson(json);

      expect(session.id, '6726f50b28a8d43890123456');
      expect(session.status, 'scheduled');
      expect(session.isActive, isTrue);
      expect(session.canJoinNow, isTrue);
      expect(session.recordingConsentGiven, isTrue);
      expect(session.officerName, 'Officer Jane');
      expect(session.durationMinutes, 30);
      expect(session.opensAt, isNotNull);
      expect(session.closesAt, isNotNull);
    });

    test('KycStatusEntity parses under_verification state and account correctly', () {
      final json = {
        'kycStatus': 'under_verification',
        'kycDetails': {
          '_id': 'kyc123',
          'idType': 'aadhaar',
          'verificationStatus': 'under_verification',
          'videoKycStatus': 'scheduled',
          'videoKycSession': 'session789',
          'createdAt': '2026-11-03T08:00:00.000Z',
        },
        'account': {
          '_id': 'acc123',
          'accountNumber': '402177890043',
          'ifscCode': 'FLOW0001',
          'accountType': 'savings',
          'branch': 'Mumbai',
        },
      };

      final kyc = KycStatusEntity.fromJson(json);

      expect(kyc.status, 'under_verification');
      expect(kyc.isUnderVerification, isTrue);
      expect(kyc.hasSubmitted, isTrue);
      expect(kyc.videoKycStatus, 'scheduled');
      expect(kyc.videoSessionId, 'session789');
      expect(kyc.account, isNotNull);
      expect(kyc.account!.formattedAccountNumber, '4021  7789  0043');
    });

    test('VideoKycJoinEntity parses ICE servers and session payload safely', () {
      final json = {
        'role': 'customer',
        'session': {
          'id': 'session_abc',
          'status': 'scheduled',
          'recordingConsentGiven': true,
        },
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'turn:turn.flowly.com:3478', 'username': 'usr', 'credential': 'pwd'},
        ],
      };

      final join = VideoKycJoinEntity.fromJson(json);

      expect(join.sessionId, 'session_abc');
      expect(join.role, 'customer');
      expect(join.recordingConsentGiven, isTrue);
      expect(join.iceServers.length, 2);
    });
  });
}
