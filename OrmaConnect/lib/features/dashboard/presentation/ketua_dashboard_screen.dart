import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/shared/providers/app_providers.dart';

class KetuaDashboardScreen extends ConsumerWidget {
  const KetuaDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final membersAsync = ref.watch(membersStreamProvider);
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final tasksAsync = ref.watch(allTasksStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('OrmaConnect — Ketua'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Sistem Absensi',
            onPressed: () => context.push('/attendance-events'),
          ),
          IconButton(
            icon: const Icon(Icons.manage_accounts_outlined),
            tooltip: 'Kelola Akun',
            onPressed: () => context.push('/manage-accounts'),
          ),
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
          ref.invalidate(membersStreamProvider);
          ref.invalidate(activitiesStreamProvider);
          ref.invalidate(allTasksStreamProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Greeting Card
              userAsync.when(
                data: (user) => Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, Color(0xFF2563EB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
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
                              : 'K',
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
                              'Selamat Datang,',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              user?.name ?? 'Ketua Organisasi',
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
                                user?.position ?? 'Ketua Umum',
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

              const SizedBox(height: 24),
              const Text(
                'Ringkasan Organisasi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Statistics Grid
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      title: 'Total Anggota',
                      value: membersAsync.when(
                        data: (m) => '${m.length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      subtitle: membersAsync.when(
                        data: (m) => '${m.where((u) => u.isActive).length} Aktif',
                        loading: () => '',
                        error: (_, __) => '',
                      ),
                      icon: Icons.groups_outlined,
                      color: AppColors.primary,
                      onTap: () => context.push('/members'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Kegiatan',
                      value: activitiesAsync.when(
                        data: (a) => '${a.length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      subtitle: activitiesAsync.when(
                        data: (a) =>
                            '${a.where((x) => x.status == AppConstants.activityOngoing).length} Berjalan',
                        loading: () => '',
                        error: (_, __) => '',
                      ),
                      icon: Icons.event_note_outlined,
                      color: AppColors.info,
                      onTap: () => context.push('/activities'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      title: 'Total Tugas',
                      value: tasksAsync.when(
                        data: (t) => '${t.length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      subtitle: tasksAsync.when(
                        data: (t) =>
                            '${t.where((x) => x.status != AppConstants.taskCompleted).length} Belum Selesai',
                        loading: () => '',
                        error: (_, __) => '',
                      ),
                      icon: Icons.assignment_outlined,
                      color: AppColors.warning,
                      onTap: () => context.push('/tasks'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Absensi Event',
                      value: 'QR Hub',
                      subtitle: 'Pantau Kehadiran',
                      icon: Icons.qr_code_2_rounded,
                      color: AppColors.roleKetua,
                      onTap: () => context.push('/attendance-events'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              // Quick Actions
              const Text(
                'Aksi Cepat',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildActionButton(
                      label: 'Tambah Akun',
                      icon: Icons.person_add_alt_1_outlined,
                      onTap: () => context.push('/manage-accounts/create'),
                    ),
                    const SizedBox(width: 10),
                    _buildActionButton(
                      label: 'Buat Kegiatan',
                      icon: Icons.add_circle_outline,
                      onTap: () => context.push('/activities/create'),
                    ),
                    const SizedBox(width: 10),
                    _buildActionButton(
                      label: 'Tugaskan Anggota',
                      icon: Icons.assignment_turned_in_outlined,
                      onTap: () => context.push('/tasks/create'),
                    ),
                    const SizedBox(width: 10),
                    _buildActionButton(
                      label: 'Buat Event Absen',
                      icon: Icons.qr_code,
                      onTap: () => context.push('/attendance/create-event'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
              // Recent Activities Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Kegiatan Terbaru',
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
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Center(
                        child: Text(
                          'Belum ada kegiatan yang dibuat.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  final topActivities = activities.take(3).toList();
                  return Column(
                    children: topActivities.map((act) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            act.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Lokasi: ${act.location.isEmpty ? "Daring / Offline" : act.location}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${act.progress}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                act.status,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          onTap: () => context.push('/activities/${act.id}'),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const LoadingSkeleton(width: double.infinity, height: 120),
                error: (e, _) => Text('Error: $e'),
              ),

              const SizedBox(height: 24),
              // Recent Tasks Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tugas Organisasi',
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
              tasksAsync.when(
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
                          'Belum ada tugas yang dibagikan.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  final topTasks = tasks.take(3).toList();
                  return Column(
                    children: topTasks.map((t) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            t.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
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
                loading: () => const LoadingSkeleton(width: double.infinity, height: 120),
                error: (e, _) => Text('Error: $e'),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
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
              subtitle,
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

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
