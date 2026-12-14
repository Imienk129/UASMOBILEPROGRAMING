import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/custom_text_field.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class TaskFormScreen extends ConsumerStatefulWidget {
  final TaskModel? existingTask;

  const TaskFormScreen({super.key, this.existingTask});

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late DateTime _deadline;
  late String _priority;
  late String _status;
  String? _assignedTo;
  String? _activityId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final item = widget.existingTask;
    _titleController = TextEditingController(text: item?.title ?? '');
    _descController = TextEditingController(text: item?.description ?? '');
    _deadline = item?.deadline ?? DateTime.now().add(const Duration(days: 3));
    _priority = item?.priority ?? AppConstants.priorityMedium;
    _status = item?.status ?? AppConstants.taskPending;
    _assignedTo = item?.assignedTo;
    _activityId = item?.activityId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime(2030),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline),
    );
    if (time == null || !mounted) return;

    setState(() {
      _deadline = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_assignedTo == null || _assignedTo!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih anggota penanggung jawab tugas.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = ref.read(currentUserProfileProvider).value;
      final isEdit = widget.existingTask != null;

      if (isEdit) {
        final updated = widget.existingTask!.copyWith(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          assignedTo: _assignedTo,
          assignedBy: user?.uid ?? widget.existingTask!.assignedBy,
          deadline: _deadline,
          priority: _priority,
          status: _status,
          activityId: _activityId,
          updatedAt: DateTime.now(),
        );
        await ref.read(taskRepositoryProvider).updateTask(updated);
      } else {
        final newTask = TaskModel(
          id: '',
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          assignedTo: _assignedTo!,
          assignedBy: user?.uid ?? '',
          deadline: _deadline,
          priority: _priority,
          status: _status,
          activityId: _activityId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await ref.read(taskRepositoryProvider).createTask(newTask);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isEdit ? 'Tugas diperbarui.' : 'Tugas berhasil dibuat.')),
        );
        context.pop();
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
    final isEdit = widget.existingTask != null;
    final membersAsync = ref.watch(membersStreamProvider);
    final activitiesAsync = ref.watch(activitiesStreamProvider);
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Tugas' : 'Buat Tugas Baru'),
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
                label: 'Judul Tugas *',
                hintText: 'Contoh: Siapkan proposal sponsorship',
                validator: (val) => val == null || val.trim().isEmpty ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _descController,
                label: 'Deskripsi / Instruksi',
                hintText: 'Tuliskan detail pekerjaan yang harus dilakukan...',
                maxLines: 4,
              ),
              const SizedBox(height: 16),

              // Penanggung Jawab Selector
              const Text('Penanggung Jawab (Anggota) *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              membersAsync.when(
                data: (members) {
                  final activeMembers = members.where((m) => m.isActive).toList();
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activeMembers.any((m) => m.uid == _assignedTo) ? _assignedTo : null,
                        hint: const Text('Pilih anggota yang bertugas...'),
                        isExpanded: true,
                        items: activeMembers.map((m) {
                          return DropdownMenuItem(
                            value: m.uid,
                            child: Text('${m.name} (${m.position.isEmpty ? m.role : m.position})'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _assignedTo = val),
                      ),
                    ),
                  );
                },
                loading: () => const Text('Memuat anggota...'),
                error: (e, _) => Text('Gagal memuat anggota: $e'),
              ),
              const SizedBox(height: 16),

              // Hubungkan dengan Kegiatan (Optional)
              const Text('Terkait Kegiatan (Opsional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                        value: activities.any((a) => a.id == _activityId) ? _activityId : null,
                        hint: const Text('Pilih kegiatan (opsional)...'),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Tidak Terkait Kegiatan Khusus')),
                          ...activities.map((a) {
                            return DropdownMenuItem(value: a.id, child: Text(a.title));
                          }),
                        ],
                        onChanged: (val) => setState(() => _activityId = val),
                      ),
                    ),
                  );
                },
                loading: () => const SizedBox(),
                error: (_, __) => const SizedBox(),
              ),
              const SizedBox(height: 16),

              // Priority & Deadline
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Prioritas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _priority,
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(value: AppConstants.priorityLow, child: Text('Rendah')),
                                DropdownMenuItem(value: AppConstants.priorityMedium, child: Text('Sedang')),
                                DropdownMenuItem(value: AppConstants.priorityHigh, child: Text('Tinggi')),
                                DropdownMenuItem(value: AppConstants.priorityUrgent, child: Text('Urgent')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _priority = val);
                              },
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
                        const Text('Tenggat Deadline', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _pickDeadline,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.access_time, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(child: Text(dateFormat.format(_deadline), style: const TextStyle(fontSize: 12))),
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
                text: isEdit ? 'Simpan Perubahan' : 'Tugaskan Sekarang',
                isLoading: _isLoading,
                onPressed: _handleSubmit,
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
