import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/models/user_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class _BenchmarkSummary {
  final String scenario;
  final String metric;
  final int samples;
  final double minMs;
  final double avgMs;
  final double p50Ms;
  final double p95Ms;
  final double p99Ms;
  final double maxMs;
  final double successRatePct;
  final String extraNote;

  _BenchmarkSummary({
    required this.scenario,
    required this.metric,
    required this.samples,
    required this.minMs,
    required this.avgMs,
    required this.p50Ms,
    required this.p95Ms,
    required this.p99Ms,
    required this.maxMs,
    required this.successRatePct,
    required this.extraNote,
  });

  String toCsvRow() {
    return '$scenario,$metric,$samples,$minMs,$avgMs,$p50Ms,$p95Ms,$p99Ms,$maxMs,$successRatePct,"$extraNote"';
  }
}

double _percentile(List<double> sorted, double p) {
  if (sorted.isEmpty) return 0;
  if (sorted.length == 1) return sorted.first;
  final index = (p / 100.0) * (sorted.length - 1);
  final lower = index.floor();
  final upper = index.ceil();
  if (lower == upper) return sorted[lower];
  final weight = index - lower;
  return sorted[lower] * (1 - weight) + sorted[upper] * weight;
}

double _round3(double v) => double.parse(v.toStringAsFixed(4));

_BenchmarkSummary _summarize(
  String scenario,
  String metric,
  List<double> valuesMs, {
  double successRatePct = 100.0,
  String extraNote = '',
}) {
  final sorted = [...valuesMs]..sort();
  final sum = sorted.fold<double>(0, (a, b) => a + b);
  final avg = sorted.isEmpty ? 0.0 : sum / sorted.length;

  return _BenchmarkSummary(
    scenario: scenario,
    metric: metric,
    samples: sorted.length,
    minMs: _round3(sorted.isEmpty ? 0 : sorted.first),
    avgMs: _round3(avg),
    p50Ms: _round3(_percentile(sorted, 50)),
    p95Ms: _round3(_percentile(sorted, 95)),
    p99Ms: _round3(_percentile(sorted, 99)),
    maxMs: _round3(sorted.isEmpty ? 0 : sorted.last),
    successRatePct: _round3(successRatePct),
    extraNote: extraNote,
  );
}

List<ActivityModel> _generateActivities(int count) {
  const statuses = [
    AppConstants.activityPlanned,
    AppConstants.activityOngoing,
    AppConstants.activityCompleted,
    AppConstants.activityCancelled,
  ];
  final now = DateTime(2026, 12, 15, 9, 0);
  return List.generate(count, (i) {
    return ActivityModel(
      id: 'act_$i',
      title: 'Kegiatan Organisasi Mahasiswa #$i — Rapat & Seminar Divisi',
      description: 'Deskripsi lengkap pelaksanaan program kerja periode 2026 ke-$i.',
      location: i % 2 == 0 ? 'Aula Gedung Rektorat Lt. 3' : 'Zoom Meeting Room $i',
      startDate: now.add(Duration(days: i)),
      endDate: now.add(Duration(days: i, hours: 3)),
      status: statuses[i % statuses.length],
      progress: (i * 7) % 101,
      createdBy: 'ketua_uid_1',
      createdAt: now,
      updatedAt: now,
    );
  });
}

List<TaskModel> _generateTasks(int count) {
  const statuses = [
    AppConstants.taskPending,
    AppConstants.taskInProgress,
    AppConstants.taskCompleted,
    AppConstants.taskCancelled,
  ];
  const priorities = [
    AppConstants.priorityLow,
    AppConstants.priorityMedium,
    AppConstants.priorityHigh,
    AppConstants.priorityUrgent,
  ];
  final now = DateTime(2026, 12, 15, 9, 0);
  return List.generate(count, (i) {
    return TaskModel(
      id: 'task_$i',
      title: 'Tugas Operasional #$i — Penyusunan Proposal & Logistik',
      description: 'Instruksi pelaksanaan tugas anggota ke-$i sebelum tenggat waktu.',
      assignedTo: 'user_${i % 30}',
      assignedBy: 'pengurus_1',
      deadline: now.add(Duration(days: (i % 14) + 1)),
      priority: priorities[i % priorities.length],
      status: statuses[i % statuses.length],
      activityId: 'act_${i % 20}',
      createdAt: now,
      updatedAt: now,
    );
  });
}

List<UserModel> _generateUsers(int count) {
  const roles = [
    AppConstants.roleKetua,
    AppConstants.rolePengurus,
    AppConstants.roleAnggota,
  ];
  final now = DateTime(2026, 12, 15, 9, 0);
  return List.generate(count, (i) {
    return UserModel(
      uid: 'uid_$i',
      name: 'Mahasiswa Anggota #$i',
      email: 'anggota$i@kampus.ac.id',
      phone: '08123456${i.toString().padLeft(4, '0')}',
      role: i == 0 ? AppConstants.roleKetua : roles[(i % 2) + 1],
      position: i == 0 ? 'Ketua Umum' : 'Divisi Program Kerja ${(i % 5) + 1}',
      isActive: i % 15 != 0,
      createdAt: now,
      updatedAt: now,
    );
  });
}

void main() {
  final summaries = <_BenchmarkSummary>[];
  final rawRows = <String>['scenario,sample_index,duration_ms,extra'];

  tearDownAll(() {
    final resultsDir = Directory('benchmarks/results');
    if (!resultsDir.existsSync()) {
      resultsDir.createSync(recursive: true);
    }

    final summaryCsv = StringBuffer(
      'scenario,metric,samples,min_ms,avg_ms,p50_ms,p95_ms,p99_ms,max_ms,success_rate_pct,extra_note\n',
    );
    for (final s in summaries) {
      summaryCsv.writeln(s.toCsvRow());
    }
    File('benchmarks/results/scenario3_flutter_client_summary.csv')
        .writeAsStringSync(summaryCsv.toString());

    File('benchmarks/results/scenario3_flutter_raw_samples.csv')
        .writeAsStringSync('${rawRows.join('\n')}\n');

    debugPrint('\n=== RINGKASAN SKENARIO 3 (FLUTTER CLIENT BENCHMARK) ===');
    for (final s in summaries) {
      debugPrint(
        '${s.scenario} | ${s.metric}: min=${s.minMs}ms avg=${s.avgMs}ms '
        'p95=${s.p95Ms}ms p99=${s.p99Ms}ms max=${s.maxMs}ms (${s.extraNote})',
      );
    }
    debugPrint('CSV tersimpan di benchmarks/results/scenario3_flutter_client_summary.csv\n');
  });

  group('Skenario 3: Client-Side Performance & Cryptography Benchmark', () {
    test('3A. AttendanceCrypto SHA-256 Generation & Validation (1.000 Iterasi)', () {
      const iterations = 1000;
      const warmup = 50;
      const salt = 'ormaconnect_sec_2026';

      // Warmup JIT
      for (var i = 0; i < warmup; i++) {
        final hash = AttendanceCrypto.generateEventToken(
          eventId: 'evt_$i',
          activityId: 'act_$i',
          timestamp: 1765770000000 + i,
          secretSalt: salt,
        );
        final payload = AttendanceCrypto.createQrPayload(
          eventId: 'evt_$i',
          activityId: 'act_$i',
          tokenHash: hash,
        );
        AttendanceCrypto.parseQrPayload(payload);
      }

      final genDurationsMs = <double>[];
      final valDurationsMs = <double>[];
      final totalDurationsMs = <double>[];
      var validCount = 0;

      final sw = Stopwatch();
      for (var i = 0; i < iterations; i++) {
        final eventId = 'evt_bench_$i';
        final activityId = 'act_bench_${i % 20}';
        final ts = 1765770000000 + i;

        // 1. Generasi tokenHash SHA-256 + QR Payload JSON
        sw
          ..reset()
          ..start();
        final tokenHash = AttendanceCrypto.generateEventToken(
          eventId: eventId,
          activityId: activityId,
          timestamp: ts,
          secretSalt: salt,
        );
        final qrPayload = AttendanceCrypto.createQrPayload(
          eventId: eventId,
          activityId: activityId,
          tokenHash: tokenHash,
        );
        sw.stop();
        final genMs = sw.elapsedMicroseconds / 1000.0;
        genDurationsMs.add(genMs);

        // 2. Parsing QR Payload + Validasi SHA-256 tokenHash
        sw
          ..reset()
          ..start();
        final parsed = AttendanceCrypto.parseQrPayload(qrPayload);
        final isValid = parsed != null &&
            parsed['eventId'] == eventId &&
            parsed['tokenHash'] == tokenHash;
        sw.stop();
        final valMs = sw.elapsedMicroseconds / 1000.0;
        valDurationsMs.add(valMs);

        final totalMs = genMs + valMs;
        totalDurationsMs.add(totalMs);
        if (isValid) validCount++;

        rawRows.add('crypto_sha256_total,$i,${_round3(totalMs)},gen=${_round3(genMs)};val=${_round3(valMs)}');
      }

      expect(validCount, equals(iterations));
      final totalTimeSec =
          totalDurationsMs.fold<double>(0, (a, b) => a + b) / 1000.0;
      final opsPerSec = totalTimeSec > 0 ? (iterations / totalTimeSec) : 0.0;

      summaries.add(_summarize(
        '3A_Crypto_Generate',
        'SHA256+QR_Encode_ms',
        genDurationsMs,
      ));
      summaries.add(_summarize(
        '3A_Crypto_Validate',
        'QR_Parse+HashMatch_ms',
        valDurationsMs,
      ));
      summaries.add(_summarize(
        '3A_Crypto_Combined',
        'FullCycle_ms',
        totalDurationsMs,
        successRatePct: (validCount / iterations) * 100,
        extraNote: 'Throughput=${opsPerSec.toStringAsFixed(0)} ops/sec',
      ));
    });

    testWidgets('3B. Riverpod StreamProvider Dispatch & Rebuild Latency (50 Updates)',
        (tester) async {
      final controller = StreamController<List<ActivityModel>>.broadcast();
      final baseList = _generateActivities(120);
      var latestProgress = -1;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activitiesStreamProvider.overrideWith((ref) => controller.stream),
          ],
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  final asyncVal = ref.watch(activitiesStreamProvider);
                  return asyncVal.when(
                    data: (items) {
                      latestProgress = items.isNotEmpty ? items.first.progress : -1;
                      return Text('Progress: $latestProgress (${items.length})');
                    },
                    loading: () => const Text('Loading'),
                    error: (e, _) => Text('Error: $e'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      controller.add(baseList);
      await tester.pump();
      await tester.pump();

      final dispatchLatencies = <double>[];
      final sw = Stopwatch();

      for (var i = 1; i <= 50; i++) {
        final updated = [
          baseList.first.copyWith(progress: i),
          ...baseList.skip(1),
        ];
        sw
          ..reset()
          ..start();
        controller.add(updated);
        // Pump pertama mem-flush microtask StreamController -> Riverpod StreamProvider
        // dan menandai Consumer dirty; pump kedua me-render widget tree baru.
        await tester.pump();
        await tester.pump();
        sw.stop();

        expect(latestProgress, equals(i));
        expect(find.text('Progress: $i (${updated.length})'), findsOneWidget);
        final ms = sw.elapsedMicroseconds / 1000.0;
        dispatchLatencies.add(ms);
        rawRows.add('riverpod_stream_dispatch,$i,${_round3(ms)},items=${updated.length}');
      }

      await controller.close();
      summaries.add(_summarize(
        '3B_Riverpod_StreamProvider',
        'EmitToWidgetRebuild_ms',
        dispatchLatencies,
        extraNote: '120_items_stream_state_dispatch',
      ));
    });

    testWidgets('3C-1. ListView Rendering 150 Activities + Scroll Frame Budget',
        (tester) async {
      final activities = _generateActivities(150);
      final frameDurationsMs = <double>[];

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: ListView.builder(
              itemCount: activities.length,
              itemBuilder: (context, index) {
                final act = activities[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(act.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(act.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: act.progress / 100,
                          backgroundColor: AppColors.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      sw.stop();
      frameDurationsMs.add(sw.elapsedMicroseconds / 1000.0);

      // Simulasi 30 frame scroll aktif (16ms budget per frame untuk 60 FPS)
      for (var f = 1; f <= 30; f++) {
        sw
          ..reset()
          ..start();
        await tester.drag(find.byType(ListView), const Offset(0, -180));
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        final ms = sw.elapsedMicroseconds / 1000.0;
        frameDurationsMs.add(ms);
        rawRows.add('listview_150_activities,$f,${_round3(ms)},scroll_frame');
      }

      final avgMs = frameDurationsMs.reduce((a, b) => a + b) / frameDurationsMs.length;
      final theoreticalFps = math.min(60.0, 1000.0 / math.max(0.01, avgMs));
      summaries.add(_summarize(
        '3C_ListView_Activities_150',
        'UI_FrameBuild_ms',
        frameDurationsMs,
        extraNote: 'EstMaxUI_FPS=${theoreticalFps.toStringAsFixed(1)}',
      ));
    });

    testWidgets('3C-2. ListView Rendering 150 Tasks with StatusBadge',
        (tester) async {
      final tasks = _generateTasks(150);
      final frameDurationsMs = <double>[];

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: ListView.builder(
              itemCount: tasks.length,
              itemBuilder: (context, index) {
                final task = tasks[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(task.title)),
                            StatusBadge.forPriority(task.priority),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Deadline: ${task.deadline.day}/${task.deadline.month}'),
                            StatusBadge.forTaskStatus(task.status),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      sw.stop();
      frameDurationsMs.add(sw.elapsedMicroseconds / 1000.0);

      for (var f = 1; f <= 30; f++) {
        sw
          ..reset()
          ..start();
        await tester.drag(find.byType(ListView), const Offset(0, -180));
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        final ms = sw.elapsedMicroseconds / 1000.0;
        frameDurationsMs.add(ms);
        rawRows.add('listview_150_tasks,$f,${_round3(ms)},scroll_frame');
      }

      final avgMs = frameDurationsMs.reduce((a, b) => a + b) / frameDurationsMs.length;
      final theoreticalFps = math.min(60.0, 1000.0 / math.max(0.01, avgMs));
      summaries.add(_summarize(
        '3C_ListView_Tasks_150',
        'UI_FrameBuild_ms',
        frameDurationsMs,
        extraNote: 'EstMaxUI_FPS=${theoreticalFps.toStringAsFixed(1)}',
      ));
    });

    testWidgets('3C-3. ListView Rendering 150 Users with Role & Status Badges',
        (tester) async {
      final users = _generateUsers(150);
      final frameDurationsMs = <double>[];

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: ListView.builder(
              itemCount: users.length,
              itemBuilder: (context, index) {
                final member = users[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(member.name.isNotEmpty ? member.name[0] : '?'),
                    ),
                    title: Text(member.name),
                    subtitle: Text('${member.position}\n${member.email}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        StatusBadge.forRole(member.role),
                        const SizedBox(height: 4),
                        StatusBadge.forAccountStatus(member.isActive),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      sw.stop();
      frameDurationsMs.add(sw.elapsedMicroseconds / 1000.0);

      for (var f = 1; f <= 30; f++) {
        sw
          ..reset()
          ..start();
        await tester.drag(find.byType(ListView), const Offset(0, -180));
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        final ms = sw.elapsedMicroseconds / 1000.0;
        frameDurationsMs.add(ms);
        rawRows.add('listview_150_users,$f,${_round3(ms)},scroll_frame');
      }

      final avgMs = frameDurationsMs.reduce((a, b) => a + b) / frameDurationsMs.length;
      final theoreticalFps = math.min(60.0, 1000.0 / math.max(0.01, avgMs));
      summaries.add(_summarize(
        '3C_ListView_Users_150',
        'UI_FrameBuild_ms',
        frameDurationsMs,
        extraNote: 'EstMaxUI_FPS=${theoreticalFps.toStringAsFixed(1)}',
      ));
    });

    testWidgets('3C-4. LoadingSkeleton Animated ListView (60 Frames @ 16ms)',
        (tester) async {
      final frameDurationsMs = <double>[];

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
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
      sw.stop();
      frameDurationsMs.add(sw.elapsedMicroseconds / 1000.0);

      // Pump 60 frame animasi kontinu (simulasi 1 detik @ 60Hz)
      for (var f = 1; f <= 60; f++) {
        sw
          ..reset()
          ..start();
        await tester.pump(const Duration(milliseconds: 16));
        sw.stop();
        final ms = sw.elapsedMicroseconds / 1000.0;
        frameDurationsMs.add(ms);
        rawRows.add('loading_skeleton_60f,$f,${_round3(ms)},anim_frame');
      }

      final avgMs = frameDurationsMs.reduce((a, b) => a + b) / frameDurationsMs.length;
      final theoreticalFps = math.min(60.0, 1000.0 / math.max(0.01, avgMs));
      summaries.add(_summarize(
        '3C_LoadingSkeleton_Anim',
        'UI_FrameBuild_ms',
        frameDurationsMs,
        extraNote: 'EstMaxUI_FPS=${theoreticalFps.toStringAsFixed(1)}',
      ));
    });
  });
}
