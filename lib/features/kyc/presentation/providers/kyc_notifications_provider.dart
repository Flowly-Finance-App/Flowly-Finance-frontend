import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_notification_entity.dart';
import '../controllers/kyc_notifications_controller.dart';

final kycNotificationsProvider =
    AsyncNotifierProvider<KycNotificationsController, KycNotificationsPage>(
  KycNotificationsController.new,
);
