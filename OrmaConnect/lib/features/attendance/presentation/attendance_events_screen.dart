import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/empty_state_widget.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class AttendanceEventsScreen extends ConsumerWidget {
  const AttendanceEventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.value;
    final canManage = user?.isKetua == true || user?.isPengurus == true;

    // Stream all attendance events
    final eventsStream = ref.watch(attendanceRepositoryProvider).streamAllEvents();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Event Absensi QR'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Riwayat Absensi Saya',
            onPressed: () => context.push('/attendance-history'),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/attendance/create-event'),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Buat Event Absen', style: TextStyle(color: Colors.white)),
            )
          : null,
      body: StreamBuilder<List<AttendanceEventModel>>(
        stream: eventsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 4,
              itemBuilder: (_, __) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LoadingSkeleton(width: double.infinity, height: 85),
              ),
            );
          }

          final events = snapshot.data ?? [];
          if (events.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.qr_code_2,
              title: 'Belum Ada Event Absensi',
              message: 'Event absensi QR yang dibuat akan muncul di halaman ini.',
              buttonText: canManage ? 'Buat Event Pertama' : null,
              onButtonPressed:
                  canManage ? () => context.push('/attendance/create-event') : null,
            );
          }

          final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final item = events[index];
              final isLive = item.isWithinTimeWindow;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            text: isLive ? 'Berlangsung' : (item.isActive ? 'Dijadwalkan' : 'Ditutup'),
                            backgroundColor: isLive
                                ? AppColors.successBackground
                                : (item.isActive ? AppColors.infoBackground : AppColors.surfaceSubtle),
                            textColor: isLive
                                ? AppColors.success
                                : (item.isActive ? AppColors.info : AppColors.textTertiary),
                            icon: isLive ? Icons.sensors : Icons.event,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Waktu: ${dateFormat.format(item.startTime)} - ${DateFormat('HH:mm').format(item.endTime)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (canManage) ...[
                            OutlinedButton.icon(
                              onPressed: () => context.push('/attendance/records/${item.id}'),
                              icon: const Icon(Icons.people_outline, size: 16),
                              label: const Text('Kehadiran', style: TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () => context.push('/attendance/qr/${item.id}', extra: item),
                              icon: const Icon(Icons.qr_code, size: 16),
                              label: const Text('Tampilkan QR', style: TextStyle(fontSize: 12)),
                            ),
                          ] else ...[
                            ElevatedButton.icon(
                              onPressed: () => context.push('/attendance/scan'),
                              icon: const Icon(Icons.qr_code_scanner, size: 16),
                              label: const Text('Scan QR Sekarang', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
