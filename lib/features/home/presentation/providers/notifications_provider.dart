import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../controllers/notifications_controller.dart';

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, NotificationsPage>(
  NotificationsController.new,
);