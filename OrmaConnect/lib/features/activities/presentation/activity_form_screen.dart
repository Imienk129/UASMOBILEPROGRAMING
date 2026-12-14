import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/custom_text_field.dart';
import 'package:organa/shared/models/activity_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class ActivityFormScreen extends ConsumerStatefulWidget {
  final ActivityModel? existingActivity;

  const ActivityFormScreen({super.key, this.existingActivity});

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _locationController;
  late DateTime _startDate;
  late DateTime _endDate;
  late String _status;
  late int _progress;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final item = widget.existingActivity;
    _titleController = TextEditingController(text: item?.title ?? '');
    _descController = TextEditingController(text: item?.description ?? '');
    _locationController = TextEditingController(text: item?.location ?? '');
    _startDate = item?.startDate ?? DateTime.now();
    _endDate = item?.endDate ?? DateTime.now().add(const Duration(hours: 3));
    _status = item?.status ?? AppConstants.activityPlanned;
    _progress = item?.progress ?? 0;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;

    setState(() {
      final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      if (isStart) {
        _startDate = combined;
      } else {
        _endDate = combined;
      }
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waktu selesai tidak boleh mendahului waktu mulai.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = ref.read(currentUserProfileProvider).value;
      final isEdit = widget.existingActivity != null;

      if (isEdit) {
        final updated = widget.existingActivity!.copyWith(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          location: _locationController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          status: _status,
          progress: _progress,
          updatedAt: DateTime.now(),
        );
        await ref.read(activityRepositoryProvider).updateActivity(updated);
      } else {
        final newActivity = ActivityModel(
          id: '',
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          location: _locationController.text.trim(),
          startDate: _startDate,
          endDate: _endDate,
          status: _status,
          progress: _progress,
          createdBy: user?.uid ?? '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await ref.read(activityRepositoryProvider).createActivity(newActivity);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEdit ? 'Kegiatan berhasil diperbarui.' : 'Kegiatan berhasil dibuat.'),
            backgroundColor: AppColors.success,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan kegiatan: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingActivity != null;
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Kegiatan' : 'Buat Kegiatan Baru'),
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
                label: 'Nama Kegiatan *',
                hintText: 'Contoh: Rapat Kerja Anggota 2026',
                validator: (val) => val == null || val.trim().isEmpty ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _locationController,
                label: 'Lokasi *',
                hintText: 'Contoh: Gedung Rektorat Lt. 3 / Zoom',
                validator: (val) => val == null || val.trim().isEmpty ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _descController,
                label: 'Deskripsi Kegiatan',
                hintText: 'Tuliskan deskripsi lengkap atau agenda...',
                maxLines: 4,
              ),
              const SizedBox(height: 20),

              // Date Selectors
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Waktu Mulai', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => _pickDateTime(isStart: true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(child: Text(dateFormat.format(_startDate), style: const TextStyle(fontSize: 12))),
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
                        const Text('Waktu Selesai', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => _pickDateTime(isStart: false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.event_available, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(child: Text(dateFormat.format(_endDate), style: const TextStyle(fontSize: 12))),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Status Dropdown
              const Text('Status Kegiatan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _status,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: AppConstants.activityPlanned, child: Text('Direncanakan (Planned)')),
                      DropdownMenuItem(value: AppConstants.activityOngoing, child: Text('Sedang Berjalan (Ongoing)')),
                      DropdownMenuItem(value: AppConstants.activityCompleted, child: Text('Selesai (Completed)')),
                      DropdownMenuItem(value: AppConstants.activityCancelled, child: Text('Dibatalkan (Cancelled)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _status = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Progress Slider
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Progres Pelaksanaan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  Text('$_progress%', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
              Slider(
                value: _progress.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                label: '$_progress%',
                activeColor: AppColors.primary,
                onChanged: (val) => setState(() => _progress = val.round()),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isLoading ? null : () => context.pop(),
                      child: const Text(
                        'Batal',
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomButton(
                      text: isEdit ? 'Simpan Perubahan' : 'Buat Kegiatan',
                      isLoading: _isLoading,
                      onPressed: _handleSubmit,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
