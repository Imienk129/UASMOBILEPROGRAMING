import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/shared/providers/app_providers.dart';

class AnggotaDashboardScreen extends ConsumerWidget {
  const AnggotaDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final myTasksAsync = ref.watch(userTasksStreamProvider);
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final myAttendanceAsync = ref.watch(userAttendanceRecordsProvider);
    final announcementsAsync = ref.watch(announcementsStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('OrmaConnect — Anggota'),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: 'Profil Saya',
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(currentUserProfileProvider);
          ref.invalidate(userTasksStreamProvider);
          ref.invalidate(activitiesStreamProvider);
          ref.invalidate(userAttendanceRecordsProvider);
          ref.invalidate(announcementsStreamProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Greeting Banner
              userAsync.when(
                data: (user) => Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0D9488), Color(0xFF14B8A6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        child: Text(
                          (user?.name.isNotEmpty == true)
                              ? user!.name[0].toUpperCase()
                              : 'A',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Halo Anggota,',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              user?.name ?? 'Anggota Organisasi',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                user?.position.isNotEmpty == true
                                    ? user!.position
                                    : 'Anggota Aktif',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                loading: () => const LoadingSkeleton(width: double.infinity, height: 100),
                error: (_, __) => const SizedBox(),
              ),

              const SizedBox(height: 20),
              // Scan QR Quick Action Banner
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.qr_code_scanner, color: AppColors.primary, size: 30),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Absensi Kegiatan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Pindai QR event yang dibagikan',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CustomButton(
                      text: 'Pindai QR',
                      width: 110,
                      height: 38,
                      onPressed: () => context.push('/attendance/scan'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              // Announcements Banner
              announcementsAsync.when(
                data: (announcements) {
                  if (announcements.isEmpty) return const SizedBox();
                  final first = announcements.first;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.notifications_active, color: AppColors.warning, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                first.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                first.description,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const SizedBox(),
                error: (_, __) => const SizedBox(),
              ),

              // Summary Stats
              Row(
                children: [
                  Expanded(
                    child: _buildSummaryBox(
                      title: 'Tugas Saya',
                      value: myTasksAsync.when(
                        data: (t) => '${t.where((x) => x.status != AppConstants.taskCompleted).length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      label: 'Tenggat Aktif',
                      icon: Icons.checklist,
                      color: AppColors.warning,
                      onTap: () => context.push('/tasks'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSummaryBox(
                      title: 'Kehadiran',
                      value: myAttendanceAsync.when(
                        data: (r) => '${r.length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      label: 'Event Diikuti',
                      icon: Icons.how_to_reg,
                      color: AppColors.success,
                      onTap: () => context.push('/attendance-history'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              // Personal Tasks Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tugas Ditugaskan ke Saya',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/tasks'),
                    child: const Text('Lihat Semua'),
                  ),
                ],
              ),
              myTasksAsync.when(
                data: (tasks) {
                  if (tasks.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Center(
                        child: Text(
                          'Bagus! Tidak ada tugas pending untuk Anda saat ini.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: tasks.take(3).map((t) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            'Deadline: ${t.deadline.day}/${t.deadline.month}/${t.deadline.year}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: StatusBadge.forTaskStatus(t.status),
                          onTap: () => context.push('/tasks/${t.id}'),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const LoadingSkeleton(width: double.infinity, height: 100),
                error: (e, _) => Text('Error: $e'),
              ),

              const SizedBox(height: 24),
              // Upcoming Activities Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Kegiatan Mendatang',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/activities'),
                    child: const Text('Lihat Semua'),
                  ),
                ],
              ),
              activitiesAsync.when(
                data: (activities) {
                  if (activities.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: Text('Belum ada agenda organisasi.')),
                      ),
                    );
                  }
                  return Column(
                    children: activities.take(3).map((act) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.surfaceSubtle,
                            child: Icon(Icons.event, color: AppColors.primary, size: 20),
                          ),
                          title: Text(act.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(act.location.isEmpty ? 'Lokasi Ditentukan Panitia' : act.location),
                          onTap: () => context.push('/activities/${act.id}'),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const LoadingSkeleton(width: double.infinity, height: 100),
                error: (e, _) => Text('Error: $e'),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryBox({
    required String title,
    required String value,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                Icon(icon, size: 20, color: color),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
