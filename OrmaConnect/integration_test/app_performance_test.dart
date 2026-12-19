// SKENARIO 3 (REAL DEVICE / EMULATOR GPU PROFILING):
// Flutter Integration Benchmark untuk mengukur:
// - AttendanceCrypto SHA-256 (1.000 iterasi) pada CPU perangkat asli
// - Frame rendering time asli: UI Thread (buildDuration), Raster Thread (rasterDuration),
//   Total Frame Span, Jank Frame Percentage (> 16.67 ms), dan Actual FPS.
//
// Cara pakai:
// Cek ID perangkat dengan `flutter devices`, lalu jalankan:
//   flutter test integration_test/app_performance_test.dart -d DEVICE_ID

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/models/user_model.dart';

double _percentile(List<double> sorted, double p) {
  if (sorted.isEmpty) return 0;
  if (sorted.length == 1) return sorted.first;
  final index = (p / 100.0) * (sorted.length - 1);
  final lo = index.floor();
  final hi = index.ceil();
  if (lo == hi) return sorted[lo];
  return sorted[lo] * (1 - (index - lo)) + sorted[hi] * (index - lo);
}

void _printFrameStats(String label, List<FrameTiming> timings) {
  if (timings.isEmpty) {
    debugPrint('[$label] Tidak ada FrameTiming yang terekam.');
    return;
  }

  final uiMs = timings.map((t) => t.buildDuration.inMicroseconds / 1000.0).toList()..sort();
  final rasterMs = timings.map((t) => t.rasterDuration.inMicroseconds / 1000.0).toList()..sort();
  final totalMs = timings.map((t) => t.totalSpan.inMicroseconds / 1000.0).toList()..sort();

  final avgUi = uiMs.reduce((a, b) => a + b) / uiMs.length;
  final avgRaster = rasterMs.reduce((a, b) => a + b) / rasterMs.length;
  final avgTotal = totalMs.reduce((a, b) => a + b) / totalMs.length;
  final jankCount = totalMs.where((ms) => ms > 16.67).length;
  final jankPct = (jankCount / totalMs.length) * 100.0;
  final effectiveFps = math.min(60.0, 1000.0 / math.max(1.0, avgTotal));

  debugPrint('=== DEVICE FRAME STATS: $label ===');
  debugPrint(
    'Frames=${timings.length} | UI_Avg=${avgUi.toStringAsFixed(2)}ms (P95=${_percentile(uiMs, 95).toStringAsFixed(2)}ms) | '
    'Raster_Avg=${avgRaster.toStringAsFixed(2)}ms (P95=${_percentile(rasterMs, 95).toStringAsFixed(2)}ms) | '
    'Total_Avg=${avgTotal.toStringAsFixed(2)}ms | Jank(>16.67ms)=${jankPct.toStringAsFixed(2)}% | '
    'FPS=${effectiveFps.toStringAsFixed(1)}',
  );
  debugPrint(
    'CSV_ROW,$label,${timings.length},${avgUi.toStringAsFixed(2)},${_percentile(uiMs, 95).toStringAsFixed(2)},'
    '${avgRaster.toStringAsFixed(2)},${_percentile(rasterMs, 95).toStringAsFixed(2)},'
    '${avgTotal.toStringAsFixed(2)},${jankPct.toStringAsFixed(2)},${effectiveFps.toStringAsFixed(1)}',
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Device Benchmark: Crypto 1000x + 150 Items ListView + LoadingSkeleton',
      (tester) async {
    // 1. Crypto Benchmark on Real Device CPU
    final cryptoLatencies = <double>[];
    final sw = Stopwatch();
    for (var i = 0; i < 1000; i++) {
      sw
        ..reset()
        ..start();
      final token = AttendanceCrypto.generateEventToken(
        eventId: 'evt_$i',
        activityId: 'act_$i',
        timestamp: 1765770000000 + i,
        secretSalt: 'ormaconnect_sec_2026',
      );
      final payload = AttendanceCrypto.createQrPayload(
        eventId: 'evt_$i',
        activityId: 'act_$i',
        tokenHash: token,
      );
      final parsed = AttendanceCrypto.parseQrPayload(payload);
      sw.stop();
      expect(parsed?['tokenHash'], equals(token));
      cryptoLatencies.add(sw.elapsedMicroseconds / 1000.0);
    }
    cryptoLatencies.sort();
    final avgCrypto = cryptoLatencies.reduce((a, b) => a + b) / cryptoLatencies.length;
    debugPrint(
      'CSV_CRYPTO,AttendanceCrypto_1000x,${cryptoLatencies.first.toStringAsFixed(4)},'
      '${avgCrypto.toStringAsFixed(4)},${_percentile(cryptoLatencies, 95).toStringAsFixed(4)},'
      '${cryptoLatencies.last.toStringAsFixed(4)}',
    );

    // 2. Real UI + Raster Thread Frame Timing Collector
    final recordedTimings = <FrameTiming>[];
    void collector(List<FrameTiming> timings) {
      recordedTimings.addAll(timings);
    }

    SchedulerBinding.instance.addTimingsCallback(collector);

    final now = DateTime.now();
    final activities = List.generate(
      150,
      (i) => ActivityModel(
        id: 'a_$i',
        title: 'Kegiatan Organisasi #$i',
        description: 'Deskripsi program kerja mahasiswa #$i',
        location: 'Aula Kampus $i',
        startDate: now.add(Duration(days: i)),
        endDate: now.add(Duration(days: i, hours: 2)),
        status: AppConstants.activityOngoing,
        progress: (i * 5) % 101,
        createdBy: 'ketua',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final tasks = List.generate(
      150,
      (i) => TaskModel(
        id: 't_$i',
        title: 'Tugas Anggota #$i',
        description: 'Detail tugas #$i',
        assignedTo: 'u_$i',
        assignedBy: 'pengurus',
        deadline: now.add(Duration(days: i + 1)),
        priority: AppConstants.priorityHigh,
        status: AppConstants.taskInProgress,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final users = List.generate(
      150,
      (i) => UserModel(
        uid: 'u_$i',
        name: 'Anggota Organisasi #$i',
        email: 'user$i@kampus.ac.id',
        phone: '08123456789',
        role: i == 0 ? AppConstants.roleKetua : AppConstants.roleAnggota,
        position: 'Divisi Kemahasiswaan',
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    // 2A. Scroll 150 Activities
    recordedTimings.clear();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            itemCount: activities.length,
            itemBuilder: (_, i) {
              final act = activities[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(act.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: act.progress / 100),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await binding.traceAction(() async {
      await tester.fling(find.byType(ListView), const Offset(0, -1500), 2000);
      await tester.pumpAndSettle();
    }, reportKey: 'scroll_150_activities');
    _printFrameStats('150_Activities_ListView', List.of(recordedTimings));

    // 2B. Scroll 150 Tasks
    recordedTimings.clear();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            itemCount: tasks.length,
            itemBuilder: (_, i) {
              final t = tasks[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(t.title),
                  subtitle: StatusBadge.forPriority(t.priority),
                  trailing: StatusBadge.forTaskStatus(t.status),
                ),
              );
            },
          ),
        ),
      ),
    );
    await binding.traceAction(() async {
      await tester.fling(find.byType(ListView), const Offset(0, -1500), 2000);
      await tester.pumpAndSettle();
    }, reportKey: 'scroll_150_tasks');
    _printFrameStats('150_Tasks_ListView', List.of(recordedTimings));

    // 2C. Scroll 150 Users
    recordedTimings.clear();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            itemCount: users.length,
            itemBuilder: (_, i) {
              final u = users[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(child: Text(u.name[0])),
                  title: Text(u.name),
                  subtitle: Text(u.email),
                  trailing: StatusBadge.forRole(u.role),
                ),
              );
            },
          ),
        ),
      ),
    );
    await binding.traceAction(() async {
      await tester.fling(find.byType(ListView), const Offset(0, -1500), 2000);
      await tester.pumpAndSettle();
    }, reportKey: 'scroll_150_users');
    _printFrameStats('150_Users_ListView', List.of(recordedTimings));

    // 2D. LoadingSkeleton Animation (60 frames)
    recordedTimings.clear();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 12,
            itemBuilder: (_, __) => const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LoadingSkeleton(width: double.infinity, height: 85),
            ),
          ),
        ),
      ),
    );
    for (var f = 0; f < 60; f++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    _printFrameStats('LoadingSkeleton_12Cards_60Frames', List.of(recordedTimings));

    SchedulerBinding.instance.removeTimingsCallback(collector);
  });
}
