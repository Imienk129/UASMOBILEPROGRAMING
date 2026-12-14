import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/shared/providers/app_providers.dart';

class PengurusDashboardScreen extends ConsumerWidget {
  const PengurusDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final tasksAsync = ref.watch(allTasksStreamProvider);
    final announcementsAsync = ref.watch(announcementsStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('OrmaConnect — Pengurus'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Absensi Event',
            onPressed: () => context.push('/attendance-events'),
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
          ref.invalidate(activitiesStreamProvider);
          ref.invalidate(allTasksStreamProvider);
          ref.invalidate(announcementsStreamProvider);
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
                      colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.secondary.withValues(alpha: 0.2),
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
                              : 'P',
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
                              user?.name ?? 'Pengurus Organisasi',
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
                                user?.position ?? 'Divisi Acara & Program',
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
              // Announcements Banner if any
              announcementsAsync.when(
                data: (announcements) {
                  if (announcements.isEmpty) return const SizedBox();
                  final first = announcements.first;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.infoBackground,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.campaign, color: AppColors.info, size: 24),
                        const SizedBox(width: 12),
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
                              const SizedBox(height: 4),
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

              // Operational Stats
              const Text(
                'Operasional Kepengurusan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildPengurusCard(
                      title: 'Kegiatan Aktif',
                      value: activitiesAsync.when(
                        data: (a) => '${a.where((x) => x.status == AppConstants.activityOngoing).length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      icon: Icons.event_available,
                      color: AppColors.primary,
                      onTap: () => context.push('/activities'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildPengurusCard(
                      title: 'Tugas Dikelola',
                      value: tasksAsync.when(
                        data: (t) => '${t.length}',
                        loading: () => '...',
                        error: (_, __) => '0',
                      ),
                      icon: Icons.task_alt,
                      color: AppColors.info,
                      onTap: () => context.push('/tasks'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              // Action Buttons
              const Text(
                'Alat Kerja Pengurus',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/tasks/create'),
                      icon: const Icon(Icons.add_task, size: 18),
                      label: const Text('Buat Tugas'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/activities/create'),
                      icon: const Icon(Icons.add_to_photos, size: 18),
                      label: const Text('Buat Kegiatan'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),
              // Ongoing Activities
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Kegiatan Organisasi',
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
                        child: Center(child: Text('Belum ada kegiatan.')),
                      ),
                    );
                  }
                  return Column(
                    children: activities.take(3).map((act) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(act.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('Progress: ${act.progress}%'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/activities/${act.id}'),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const LoadingSkeleton(width: double.infinity, height: 100),
                error: (e, _) => Text('Error: $e'),
              ),

              const SizedBox(height: 24),
              // Tasks progress
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pantauan Progres Tugas',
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
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: Text('Belum ada tugas dibuat.')),
                      ),
                    );
                  }
                  return Column(
                    children: tasks.take(3).map((t) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('Prioritas: ${t.priority.toUpperCase()}'),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPengurusCard({
    required String title,
    required String value,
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
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 12),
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
              title,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
