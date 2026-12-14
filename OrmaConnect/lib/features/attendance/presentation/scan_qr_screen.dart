import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class ScanQrScreen extends ConsumerStatefulWidget {
  const ScanQrScreen({super.key});

  @override
  ConsumerState<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends ConsumerState<ScanQrScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );
  bool _isProcessing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.isEmpty) return;

    setState(() => _isProcessing = true);

    try {
      final payload = AttendanceCrypto.parseQrPayload(rawValue);
      if (payload == null) {
        throw Exception('QR Code tidak valid atau bukan berasal dari OrmaConnect.');
      }

      final eventId = payload['eventId'] as String;
      final tokenHash = payload['tokenHash'] as String;

      final event = await ref.read(attendanceRepositoryProvider).getEvent(eventId);
      if (event == null || !event.isActive) {
        throw Exception('Sesi absensi ini tidak ditemukan atau telah ditutup.');
      }

      if (event.tokenHash != tokenHash) {
        throw Exception('Token keamanan QR Code tidak cocok.');
      }

      if (!event.isWithinTimeWindow) {
        throw Exception('Waktu pengisian absensi telah berakhir.');
      }

      final currentUser = ref.read(currentUserProfileProvider).value;
      if (currentUser == null) {
        throw Exception('Pengguna belum terautentikasi.');
      }

      final alreadyAttended = await ref.read(attendanceRepositoryProvider).hasUserAttended(
            eventId,
            currentUser.uid,
          );

      if (alreadyAttended) {
        throw Exception('Anda sudah melakukan absensi untuk sesi ini sebelumnya.');
      }

      // Record attendance
      final record = AttendanceRecordModel(
        id: '${eventId}_${currentUser.uid}',
        eventId: eventId,
        userId: currentUser.uid,
        userName: currentUser.name,
        attendanceTime: DateTime.now(),
        status: 'present',
      );

      await ref.read(attendanceRepositoryProvider).recordAttendance(record);

      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.success),
              SizedBox(width: 8),
              Text('Absensi Berhasil!'),
            ],
          ),
          content: Text(
            'Kehadiran Anda pada "${event.title}" telah tercatat pada sistem.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.pop();
              },
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: AppColors.error),
              SizedBox(width: 8),
              Text('Gagal Absensi'),
            ],
          ),
          content: Text(e.toString().replaceAll('Exception: ', '')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
      setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Pindai QR Absensi'),
        actions: [
          IconButton(
            icon: ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, state, child) {
                return Icon(
                  state.torchState == TorchState.on ? Icons.flash_on : Icons.flash_off,
                  color: Colors.white,
                );
              },
            ),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleBarcode,
          ),
          // Scanner Overlay Window
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primaryLight, width: 2.5),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Positioned(
            bottom: 48,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Arahkan kamera ke QR Code absensi yang ditampilkan panitia kegiatan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
