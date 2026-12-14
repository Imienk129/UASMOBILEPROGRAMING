import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/empty_state_widget.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class AttendanceHistoryScreen extends ConsumerWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(userAttendanceRecordsProvider);
    String formatAttendanceTime(DateTime? dt) {
      if (dt == null) return '-';
      try {
        return DateFormat('EEEE, dd MMM yyyy • HH:mm', 'id_ID').format(dt);
      } catch (_) {
        return dt.toString().substring(0, 16);
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Riwayat Kehadiran Saya'),
      ),
      body: historyAsync.when(
        data: (records) {
          if (records.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.history_toggle_off,
              title: 'Belum Ada Kehadiran',
              message: 'Anda belum pernah melakukan absensi pada kegiatan organisasi.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final item = records[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.successBackground,
                    child: Icon(Icons.check, color: AppColors.success, size: 20),
                  ),
                  title: Text(
                    'Event ID: ${item.eventId.substring(0, item.eventId.length > 8 ? 8 : item.eventId.length)}...',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    formatAttendanceTime(item.attendanceTime),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  trailing: const StatusBadge(
                    text: 'Hadir',
                    backgroundColor: AppColors.successBackground,
                    textColor: AppColors.success,
                  ),
                ),
              );
            },
          );
        },
        loading: () => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: 4,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LoadingSkeleton(width: double.infinity, height: 70),
          ),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class AttendanceEventRecordsScreen extends ConsumerWidget {
  final String eventId;

  const AttendanceEventRecordsScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordsStream = ref.watch(attendanceRepositoryProvider).streamRecordsForEvent(eventId);
    final dateFormat = DateFormat('HH:mm:ss • dd MMM yyyy');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Daftar Peserta Hadir'),
      ),
      body: StreamBuilder<List<AttendanceRecordModel>>(
        stream: recordsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.person_off_outlined,
              title: 'Belum Ada Peserta',
              message: 'Belum ada anggota yang melakukan scan absensi untuk sesi ini.',
            );
          }

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                color: AppColors.surface,
                child: Text(
                  'Total Kehadiran: ${records.length} Anggota',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final item = records[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.surfaceSubtle,
                          child: Text('${index + 1}'),
                        ),
                        title: Text(
                          item.userName.isNotEmpty ? item.userName : 'UID: ${item.userId}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        subtitle: Text(
                          'Waktu: ${dateFormat.format(item.attendanceTime)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        trailing: const StatusBadge(
                          text: 'Terverifikasi',
                          backgroundColor: AppColors.successBackground,
                          textColor: AppColors.success,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
