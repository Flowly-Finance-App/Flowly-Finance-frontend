import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/menu_item_entity.dart';
import '../../domain/entities/profile_entity.dart';
import '../../domain/entities/support_ticket_entity.dart';
import '../../domain/repository/more_repository.dart';
import '../datasource/more_remote_datasource.dart';

class MoreRepositoryImpl implements MoreRepository {
  final MoreRemoteDataSource _remote;

  MoreRepositoryImpl(this._remote);

  @override
  List<MenuItemEntity> getMenuItems() {
    return const [
      MenuItemEntity(
        id: 'kyc',
        title: 'KYC Verification',
        subtitle: 'View KYC status & documents',
        icon: Icons.verified_user_outlined,
      ),
      MenuItemEntity(
        id: 'security',
        title: 'Security',
        subtitle: 'Change MPIN and password',
        icon: Icons.security_outlined,
      ),
      MenuItemEntity(
        id: 'support',
        title: 'Help & Support',
        subtitle: 'FAQs and customer care',
        icon: Icons.help_outline,
      ),
    ];
  }

  @override
  Future<void> logout() {
    return _remote.logout();
  }

  // ---------- Profile ----------

  @override
  Future<ProfileEntity> fetchProfile() async =>
      ProfileEntity.fromJson(await _remote.fetchProfile());

  @override
  Future<String> updateProfile({required String name, required String phone}) =>
      _remote.updateProfile(name: name, phone: phone);

  @override
  Future<String> uploadAvatar(String filePath) => _remote.uploadAvatar(filePath);

  @override
  Future<String> deleteAvatar() => _remote.deleteAvatar();

  // ---------- Support ----------

  @override
  Future<List<SupportTicketEntity>> fetchTickets() async {
    final raw = await _remote.fetchMyTickets();
    return raw
        .whereType<Map>()
        .map((e) => SupportTicketEntity.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<SupportTicketEntity> fetchTicket(String id) async =>
      SupportTicketEntity.fromJson(await _remote.fetchMyTicket(id));

  @override
  Future<String> createTicket({required String subject, required String message}) =>
      _remote.createTicket(subject: subject, message: message);

  @override
  Future<String> replyTicket({required String id, required String message}) =>
      _remote.replyTicket(id: id, message: message);
}

final moreRepositoryProvider = Provider<MoreRepository>((ref) {
  final remote = ref.watch(moreRemoteDataSourceProvider);
  return MoreRepositoryImpl(remote);
});