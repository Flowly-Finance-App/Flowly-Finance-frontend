import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../domain/entities/support_ticket_entity.dart';
import '../providers/more_actions_provider.dart';
import '../providers/more_data_providers.dart';
import '../widgets/more_widgets.dart';

/// One support ticket with its conversation and a reply box
/// (GET /support-tickets/my/:id, POST /support-tickets/my/:id/reply).
class TicketDetailScreen extends ConsumerStatefulWidget {
  final String ticketId;
  const TicketDetailScreen({super.key, required this.ticketId});

  @override
  ConsumerState<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final _replyCtrl = TextEditingController();

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    final result = await ref
        .read(moreActionsProvider.notifier)
        .replyTicket(id: widget.ticketId, message: text);
    if (!mounted) return;
    if (result.ok) {
      _replyCtrl.clear();
      FocusScope.of(context).unfocus();
    } else {
      showAppSnackBar(context, message: result.message, type: MessageType.error);
    }
  }

  Color _statusColor(SupportTicketEntity t) {
    if (t.isClosed) return AppColors.textSecondary;
    if (t.isResolved) return AppColors.success;
    if (t.isInProgress) return AppColors.primary;
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final ticketAsync = ref.watch(supportTicketProvider(widget.ticketId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Ticket', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: ticketAsync.when(
          loading: () => const LoadingIndicator(message: 'Loading ticket...'),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                MessageBanner(
                  type: MessageType.error,
                  message: 'Could not load this ticket: $error',
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Try Again',
                  onPressed: () => ref.invalidate(supportTicketProvider(widget.ticketId)),
                ),
              ],
            ),
          ),
          data: _content,
        ),
      ),
    );
  }

  Widget _content(SupportTicketEntity t) {
    final busy = ref.watch(moreActionsProvider);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(supportTicketProvider(widget.ticketId)),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                MoreCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.subject,
                              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          MoreStatusChip(label: t.statusLabel, color: _statusColor(t)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          t.ticketNumber,
                          if (t.createdAt != null) formatDate(t.createdAt),
                        ].join('  \u2022  '),
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                if (t.message.isNotEmpty)
                  _bubble(
                    sender: 'You',
                    message: t.message,
                    date: t.createdAt,
                    fromStaff: false,
                  ),
                for (final r in t.replies)
                  _bubble(
                    sender: r.fromStaff
                        ? (r.sender.isNotEmpty ? r.sender : 'Support team')
                        : 'You',
                    message: r.message,
                    date: r.createdAt,
                    fromStaff: r.fromStaff,
                  ),
                if (!t.canReply)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      'This ticket is closed. Raise a new ticket if you still need help.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (t.canReply)
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _replyCtrl,
                    enabled: !busy,
                    minLines: 1,
                    maxLines: 4,
                    style: AppTextStyles.body,
                    decoration: const InputDecoration(hintText: 'Write a reply...'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.send_rounded, color: AppColors.primary),
                        onPressed: _send,
                      ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bubble({
    required String sender,
    required String message,
    required DateTime? date,
    required bool fromStaff,
  }) {
    return Align(
      alignment: fromStaff ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: fromStaff ? AppColors.surface : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date != null ? '$sender  \u2022  ${formatDate(date)}' : sender,
              style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(message, style: AppTextStyles.body),
          ],
        ),
      ),
    );
  }
}