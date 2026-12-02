import '../entities/menu_item_entity.dart';
import '../entities/profile_entity.dart';
import '../entities/support_ticket_entity.dart';

abstract class MoreRepository {
  List<MenuItemEntity> getMenuItems();
  Future<void> logout();

  // ---- Profile ----
  Future<ProfileEntity> fetchProfile();
  Future<String> updateProfile({required String name, required String phone});
  Future<String> uploadAvatar(String filePath);
  Future<String> deleteAvatar();

  // ---- Support ----
  Future<List<SupportTicketEntity>> fetchTickets();
  Future<SupportTicketEntity> fetchTicket(String id);
  Future<String> createTicket({required String subject, required String message});
  Future<String> replyTicket({required String id, required String message});
}