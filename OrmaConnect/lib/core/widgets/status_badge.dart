import 'package:flutter/material.dart';
import 'package:organa/core/constants/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.text,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
  });

  factory StatusBadge.forTaskStatus(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const StatusBadge(
          text: 'Selesai',
          backgroundColor: AppColors.successBackground,
          textColor: AppColors.success,
          icon: Icons.check_circle_outline,
        );
      case 'in_progress':
        return const StatusBadge(
          text: 'Sedang Berjalan',
          backgroundColor: AppColors.infoBackground,
          textColor: AppColors.info,
          icon: Icons.timelapse,
        );
      case 'cancelled':
        return const StatusBadge(
          text: 'Dibatalkan',
          backgroundColor: AppColors.errorBackground,
          textColor: AppColors.error,
          icon: Icons.cancel_outlined,
        );
      case 'pending':
      default:
        return const StatusBadge(
          text: 'Pending',
          backgroundColor: AppColors.warningBackground,
          textColor: AppColors.warning,
          icon: Icons.schedule,
        );
    }
  }

  factory StatusBadge.forPriority(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return const StatusBadge(
          text: 'Urgent',
          backgroundColor: Color(0xFFFEE2E2),
          textColor: AppColors.priorityUrgent,
          icon: Icons.warning_amber_rounded,
        );
      case 'high':
        return const StatusBadge(
          text: 'Tinggi',
          backgroundColor: Color(0xFFFEF3C7),
          textColor: AppColors.priorityHigh,
        );
      case 'medium':
        return const StatusBadge(
          text: 'Sedang',
          backgroundColor: Color(0xFFDBEAFE),
          textColor: AppColors.priorityMedium,
        );
      case 'low':
      default:
        return const StatusBadge(
          text: 'Rendah',
          backgroundColor: Color(0xFFD1FAE5),
          textColor: AppColors.priorityLow,
        );
    }
  }

  factory StatusBadge.forRole(String role) {
    switch (role.toLowerCase()) {
      case 'ketua':
        return const StatusBadge(
          text: 'Ketua',
          backgroundColor: Color(0xFFEDE9FE),
          textColor: AppColors.roleKetua,
          icon: Icons.shield,
        );
      case 'pengurus':
        return const StatusBadge(
          text: 'Pengurus',
          backgroundColor: Color(0xFFDBEAFE),
          textColor: AppColors.rolePengurus,
          icon: Icons.manage_accounts,
        );
      case 'anggota':
      default:
        return const StatusBadge(
          text: 'Anggota',
          backgroundColor: Color(0xFFCCFBF1),
          textColor: AppColors.roleAnggota,
          icon: Icons.person_outline,
        );
    }
  }

  factory StatusBadge.forAccountStatus(bool isActive) {
    if (isActive) {
      return const StatusBadge(
        text: 'Aktif',
        backgroundColor: AppColors.successBackground,
        textColor: AppColors.success,
        icon: Icons.check_circle,
      );
    }
    return const StatusBadge(
      text: 'Nonaktif',
      backgroundColor: AppColors.errorBackground,
      textColor: AppColors.error,
      icon: Icons.block,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
