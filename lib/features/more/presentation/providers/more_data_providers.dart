import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/more_repository_impl.dart';
import '../../domain/entities/profile_entity.dart';
import '../../domain/entities/support_ticket_entity.dart';

class AvatarVersionController extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// Incremented whenever the profile photo changes so avatars reload cleanly.
final avatarVersionProvider =
    NotifierProvider<AvatarVersionController, int>(
  AvatarVersionController.new,
);

/// The customer's profile (GET /auth/me).
final profileProvider = FutureProvider.autoDispose<ProfileEntity>((ref) {
  return ref.watch(moreRepositoryProvider).fetchProfile();
});

/// The customer's support tickets (GET /support-tickets/my), newest first.
final supportTicketsProvider =
    FutureProvider.autoDispose<List<SupportTicketEntity>>((ref) async {
  final tickets = await ref.watch(moreRepositoryProvider).fetchTickets();
  final sorted = [...tickets]..sort((a, b) {
      final aDate = a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
  return sorted;
});

/// One ticket with its conversation (GET /support-tickets/my/:id).
final supportTicketProvider =
    FutureProvider.autoDispose.family<SupportTicketEntity, String>((ref, id) {
  return ref.watch(moreRepositoryProvider).fetchTicket(id);
});