import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/utils/api_error.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/error_success_widget.dart';
import '../../domain/entities/support_ticket_entity.dart';
import '../providers/more_data_providers.dart';
import '../widgets/more_widgets.dart';
import '../widgets/new_ticket_sheet.dart';
import 'ticket_detail_screen.dart';

class _Faq {
  final String question;
  final String answer;
  const _Faq(this.question, this.answer);
}

const _faqs = <_Faq>[
  _Faq(
    'How do I complete my KYC?',
    'Go to More > KYC Verification, fill in your details and upload your PAN, '
        'Aadhaar and a selfie. You can follow the status there; if a video '
        'verification is scheduled, you will see it on the same screen.',
  ),
  _Faq(
    'How do I add money to my savings account?',
    'Open Payments > Savings and tap Add Money. Enter the amount and pay by '
        'card. The balance is updated once the payment is confirmed.',
  ),
  _Faq(
    'How do I pay an EMI?',
    'Open Payments > EMI Dues, choose the EMI and pay from your account '
        'balance or by card. Your payments and receipts are under Payment History.',
  ),
  _Faq(
    'Why can I not withdraw cash in the app?',
    'Cash withdrawals are processed in person by a bank worker at the branch '
        'counter. Once the branch has processed it, the transaction appears in '
        'your Transaction History.',
  ),
  _Faq(
    'How do I apply for a loan and sign the agreement?',
    'Use the Apply tab to choose a loan and submit your details and '
        'documents. After sanction, open the application under Loan, accept '
        'the sanction letter and e-sign the agreement.',
  ),
  _Faq(
    'I forgot my MPIN. What should I do?',
    'Go to More > Security > Change MPIN. We e-mail a 6-digit code to your '
        'registered address, and you can then set a new MPIN. On the login '
        'screen you can also use "Forgot MPIN".',
  ),
];

/// Help & Support: raise a ticket, follow your tickets and read the FAQs.
class HelpSupportScreen extends ConsumerWidget {
  const HelpSupportScreen({super.key});

  Color _statusColor(SupportTicketEntity t) {
    if (t.isClosed) return AppColors.textSecondary;
    if (t.isResolved) return AppColors.success;
    if (t.isInProgress) return AppColors.primary;
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(supportTicketsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        title: Text('Help & Support', style: AppTextStyles.subheading),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(supportTicketsProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              AppButton(
                label: 'Raise a Support Ticket',
                onPressed: () => showNewTicketSheet(context),
              ),
              const MoreSectionTitle('My Tickets'),
              ticketsAsync.when<Widget>(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Column(
                  children: [
                    MessageBanner(
                      type: MessageType.error,
                      message: 'Could not load your tickets: ${apiErrorMessage(e)}',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      label: 'Try Again',
                      isOutlined: true,
                      onPressed: () => ref.invalidate(supportTicketsProvider),
                    ),
                  ],
                ),
                data: (tickets) {
                  if (tickets.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        'You have not raised any tickets yet.',
                        style: AppTextStyles.bodySecondary,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final t in tickets)
                        MoreCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TicketDetailScreen(ticketId: t.id),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.subject,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 2),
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
                              const SizedBox(width: AppSpacing.sm),
                              MoreStatusChip(label: t.statusLabel, color: _statusColor(t)),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              const MoreSectionTitle('Frequently Asked Questions'),
              for (final faq in _faqs)
                MoreCard(
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.md, 0, AppSpacing.md, AppSpacing.md,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Text(
                        faq.question,
                        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      children: [Text(faq.answer, style: AppTextStyles.bodySecondary)],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Cannot find what you need? Raise a ticket and our team will reply in the app.',
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}