import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../domain/entities/loan_application_entity.dart';

class LoanStatusChip extends StatelessWidget {
  final LoanStage stage;
  const LoanStatusChip({super.key, required this.stage});

  Color get _color {
    switch (stage) {
      case LoanStage.active:
      case LoanStage.closed:
        return AppColors.success;
      case LoanStage.rejected:
      case LoanStage.cancelled:
        return AppColors.error;
      case LoanStage.documentsRequired:
      case LoanStage.sanctioned:
      case LoanStage.awaitingEsign:
        return AppColors.warning;
      case LoanStage.underReview:
      case LoanStage.approved:
      case LoanStage.awaitingDisbursal:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        stage.label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}