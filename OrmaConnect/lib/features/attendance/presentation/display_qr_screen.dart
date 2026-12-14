import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class DisplayQrScreen extends ConsumerWidget {
  final String eventId;
  final AttendanceEventModel? event;

  const DisplayQrScreen({super.key, required this.eventId, this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveEventAsync = ref.watch(attendanceRepositoryProvider).getEvent(eventId);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('QR Code Absensi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.people_alt_outlined),
            tooltip: 'Daftar Kehadiran',
            onPressed: () => context.push('/attendance/records/$eventId'),
          ),
        ],
      ),
      body: FutureBuilder<AttendanceEventModel?>(
        future: event != null ? Future.value(event) : liveEventAsync,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final evt = snapshot.data;
          if (evt == null) {
            return const Center(child: Text('Data event absensi tidak ditemukan.'));
          }

          final qrData = AttendanceCrypto.createQrPayload(
            eventId: evt.id,
            activityId: evt.activityId,
            tokenHash: evt.tokenHash,
          );

          final dateFormat = DateFormat('HH:mm');

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            evt.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Berlaku hingga ${dateFormat.format(evt.endTime)} WIB',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // QR Code Container
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border, width: 2),
                            ),
                            child: QrImageView(
                              data: qrData,
                              version: QrVersions.auto,
                              size: 240,
                              backgroundColor: Colors.white,
                              errorCorrectionLevel: QrErrorCorrectLevel.M,
                            ),
                          ),
                          const SizedBox(height: 18),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Token Aktif & Terenkripsi SHA-256',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    CustomButton(
                      text: 'Lihat Daftar Peserta Hadir',
                      icon: Icons.how_to_reg,
                      onPressed: () => context.push('/attendance/records/$eventId'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
