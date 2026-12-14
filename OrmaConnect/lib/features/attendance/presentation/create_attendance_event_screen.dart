import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/utils/attendance_crypto.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/custom_text_field.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/models/attendance_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class CreateAttendanceEventScreen extends ConsumerStatefulWidget {
  final ActivityModel? initialActivity;

  const CreateAttendanceEventScreen({super.key, this.initialActivity});

  @override
  ConsumerState<CreateAttendanceEventScreen> createState() =>
      _CreateAttendanceEventScreenState();
}

class _CreateAttendanceEventScreenState
    extends ConsumerState<CreateAttendanceEventScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  String? _selectedActivityId;
  DateTime _startTime = DateTime.now();
  DateTime _endTime = DateTime.now().add(const Duration(hours: 2));
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.initialActivity != null
          ? 'Absensi: ${widget.initialActivity!.title}'
          : '',
    );
    _selectedActivityId = widget.initialActivity?.id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;

    setState(() {
      final now = DateTime.now();
      final updated = DateTime(now.year, now.month, now.day, time.hour, time.minute);
      if (isStart) {
        _startTime = updated;
      } else {
        _endTime = updated;
      }
    });
  }

  Future<void> _handleCreateEvent() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endTime.isBefore(_startTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waktu penutupan absensi harus setelah waktu buka.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = ref.read(currentUserProfileProvider).value;
      final tempEventId = const Uuid().v4();
      final tokenHash = AttendanceCrypto.generateEventToken(
        eventId: tempEventId,
        activityId: _selectedActivityId ?? 'general',
        timestamp: _startTime.millisecondsSinceEpoch,
        secretSalt: 'ormaconnect_sec_2026',
      );

      final event = AttendanceEventModel(
        id: '',
        activityId: _selectedActivityId ?? '',
        title: _titleController.text.trim(),
        tokenHash: tokenHash,
        startTime: _startTime,
        endTime: _endTime,
        isActive: true,
        createdBy: user?.uid ?? '',
        createdAt: DateTime.now(),
      );

      final newId = await ref.read(attendanceRepositoryProvider).createEvent(event);

      if (mounted) {
        final createdWithId = AttendanceEventModel(
          id: newId,
          activityId: event.activityId,
          title: event.title,
          tokenHash: event.tokenHash,
          startTime: event.startTime,
          endTime: event.endTime,
          isActive: event.isActive,
          createdBy: event.createdBy,
          createdAt: event.createdAt,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event absensi QR berhasil dibuat!')),
        );

        // Replace route directly to QR display
        context.pushReplacement('/attendance/qr/$newId', extra: createdWithId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final timeFormat = DateFormat('HH:mm');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Buat Event Absensi QR'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomTextField(
                controller: _titleController,
                label: 'Nama Sesi Absensi *',
                hintText: 'Contoh: Presensi Kehadiran Raker 2026',
                validator: (v) => v == null || v.trim().isEmpty ? 'Nama sesi wajib diisi' : null,
              ),
              const SizedBox(height: 16),

              // Activity selector (optional)
              const Text('Tautkan Kegiatan (Opsional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              activitiesAsync.when(
                data: (activities) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activities.any((a) => a.id == _selectedActivityId)
                            ? _selectedActivityId
                            : null,
                        hint: const Text('Pilih kegiatan terkait...'),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Tidak Terkait Kegiatan Khusus')),
                          ...activities.map((a) {
                            return DropdownMenuItem(value: a.id, child: Text(a.title));
                          }),
                        ],
                        onChanged: (val) => setState(() => _selectedActivityId = val),
                      ),
                    ),
                  );
                },
                loading: () => const SizedBox(),
                error: (_, __) => const SizedBox(),
              ),
              const SizedBox(height: 16),

              // Time Window Selection
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Waktu Buka Absen', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => _pickTime(isStart: true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.access_time, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Text(timeFormat.format(_startTime), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Waktu Tutup Absen', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => _pickTime(isStart: false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.timer_off_outlined, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Text(timeFormat.format(_endTime), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              CustomButton(
                text: 'Hasilkan QR Code Event',
                icon: Icons.qr_code,
                isLoading: _isLoading,
                onPressed: _handleCreateEvent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
