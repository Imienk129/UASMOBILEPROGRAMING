import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class ActivityDetailScreen extends ConsumerWidget {
  final String activityId;

  const ActivityDetailScreen({super.key, required this.activityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final userAsync = ref.watch(currentUserProfileProvider);
    final canManage = userAsync.value?.isKetua == true || userAsync.value?.isPengurus == true;

    Future<void> confirmDelete(BuildContext context, ActivityModel activity) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hapus Kegiatan'),
          content: Text(
            'Apakah Anda yakin ingin menghapus kegiatan "${activity.title}"?\n\n'
            'Kegiatan yang dihapus permanen tidak dapat ditampilkan atau dipulihkan kembali.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      try {
        await ref.read(activityRepositoryProvider).deleteActivity(activity.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kegiatan berhasil dihapus.'),
              backgroundColor: AppColors.success,
            ),
          );
          context.pop();
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus kegiatan: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Kegiatan'),
        actions: [
          if (canManage) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Kegiatan',
              onPressed: () {
                final activity = activitiesAsync.value?.firstWhere(
                  (a) => a.id == activityId,
                  orElse: () => ActivityModel(
                    id: '',
                    title: '',
                    description: '',
                    location: '',
                    startDate: DateTime.now(),
                    endDate: DateTime.now(),
                    status: 'planned',
                    progress: 0,
                    createdBy: '',
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                );
                if (activity != null && activity.id.isNotEmpty) {
                  context.push('/activities/$activityId/edit', extra: activity);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: 'Hapus Kegiatan',
              onPressed: () {
                final activity = activitiesAsync.value?.firstWhere(
                  (a) => a.id == activityId,
                  orElse: () => ActivityModel(
                    id: '',
                    title: '',
                    description: '',
                    location: '',
                    startDate: DateTime.now(),
                    endDate: DateTime.now(),
                    status: 'planned',
                    progress: 0,
                    createdBy: '',
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                );
                if (activity != null && activity.id.isNotEmpty) {
                  confirmDelete(context, activity);
                }
              },
            ),
          ],
        ],
      ),
      body: activitiesAsync.when(
        data: (activities) {
          final activity = activities.firstWhere(
            (a) => a.id == activityId,
            orElse: () => ActivityModel(
              id: '',
              title: 'Tidak Ditemukan',
              description: '',
              location: '',
              startDate: DateTime.now(),
              endDate: DateTime.now(),
              status: 'planned',
              progress: 0,
              createdBy: '',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

          if (activity.id.isEmpty) {
            return const Center(child: Text('Kegiatan tidak ditemukan atau telah dihapus.'));
          }

          String formatDateTime(DateTime? dt) {
            if (dt == null) return 'Waktu belum ditentukan';
            try {
              return DateFormat('EEEE, dd MMMM yyyy • HH:mm', 'id_ID').format(dt);
            } catch (_) {
              try {
                return DateFormat('dd MMM yyyy, HH:mm').format(dt);
              } catch (_) {
                return dt.toString().substring(0, 16);
              }
            }
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.infoBackground,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              activity.status.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.info,
                              ),
                            ),
                          ),
                          Text(
                            '${activity.progress}% Selesai',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        activity.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: activity.progress / 100,
                          minHeight: 8,
                          backgroundColor: AppColors.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                // Details Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Informasi Waktu & Lokasi',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        icon: Icons.calendar_today_outlined,
                        title: 'Mulai',
                        content: formatDateTime(activity.startDate),
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.event_available_outlined,
                        title: 'Selesai',
                        content: formatDateTime(activity.endDate),
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(
                        icon: Icons.location_on_outlined,
                        title: 'Lokasi Pelaksanaan',
                        content: activity.location.isEmpty ? 'Ditentukan Panitia' : activity.location,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                // Description Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Deskripsi Kegiatan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        activity.description.isEmpty
                            ? 'Tidak ada rincian deskripsi tambahan.'
                            : activity.description,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                if (canManage) ...[
                  const SizedBox(height: 24),
                  CustomButton(
                    text: 'Buat Event Absensi Kegiatan Ini',
                    icon: Icons.qr_code_2,
                    onPressed: () => context.push(
                      '/attendance/create-event',
                      extra: activity,
                    ),
                  ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                content,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
