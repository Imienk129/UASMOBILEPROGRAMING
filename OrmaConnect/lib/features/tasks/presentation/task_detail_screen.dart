import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class TaskDetailScreen extends ConsumerStatefulWidget {
  final String taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  bool _isUpdating = false;

  Future<void> _updateStatus(String newStatus) async {
    setState(() => _isUpdating = true);
    try {
      await ref.read(taskRepositoryProvider).updateTaskStatus(widget.taskId, newStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status tugas diperbarui ke $newStatus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.value;
    final isAnggota = user?.isAnggota == true;
    final tasksAsync = isAnggota
        ? ref.watch(userTasksStreamProvider)
        : ref.watch(allTasksStreamProvider);
    final membersAsync = ref.watch(membersStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Tugas'),
        actions: [
          if (user?.isKetua == true || user?.isPengurus == true)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Tugas',
              onPressed: () => context.push('/tasks/${widget.taskId}/edit'),
            ),
        ],
      ),
      body: tasksAsync.when(
        data: (tasks) {
          final task = tasks.firstWhere(
            (t) => t.id == widget.taskId,
            orElse: () => TaskModel(
              id: '',
              title: 'Tidak Ditemukan',
              description: '',
              assignedTo: '',
              assignedBy: '',
              deadline: DateTime.now(),
              priority: 'low',
              status: 'pending',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

          if (task.id.isEmpty) {
            return const Center(child: Text('Tugas tidak ditemukan atau telah dihapus.'));
          }

          String formatDeadline(DateTime? dt) {
            if (dt == null) return 'Tidak ditentukan';
            try {
              return DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(dt);
            } catch (_) {
              try {
                return DateFormat('dd MMM yyyy').format(dt);
              } catch (_) {
                return dt.toString().substring(0, 10);
              }
            }
          }
          final members = membersAsync.value ?? [];
          final assignee = members.firstWhere(
            (m) => m.uid == task.assignedTo,
            orElse: () => members.isNotEmpty ? members.first : null as dynamic,
          );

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
                          StatusBadge.forPriority(task.priority),
                          StatusBadge.forTaskStatus(task.status),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        task.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                // Assignment & Deadline Card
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
                        'Penugasan & Waktu',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      _buildRow(
                        icon: Icons.person_outline,
                        label: 'Penanggung Jawab',
                        value: assignee.name.isNotEmpty ? assignee.name : 'ID: ${task.assignedTo}',
                      ),
                      const Divider(height: 24),
                      _buildRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Tenggat Waktu (Deadline)',
                        value: formatDeadline(task.deadline),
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
                        'Deskripsi Instruksi',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        task.description.isEmpty
                            ? 'Tidak ada rincian deskripsi tambahan.'
                            : task.description,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                // Status Update Controls (Anggota can update status of own task; Ketua/Pengurus can update any)
                const Text(
                  'Ubah Status Tugas',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        text: 'Pending',
                        height: 42,
                        isOutlined: task.status != AppConstants.taskPending,
                        backgroundColor: AppColors.warning,
                        isLoading: _isUpdating && task.status != AppConstants.taskPending,
                        onPressed: () => _updateStatus(AppConstants.taskPending),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomButton(
                        text: 'In Progress',
                        height: 42,
                        isOutlined: task.status != AppConstants.taskInProgress,
                        backgroundColor: AppColors.info,
                        isLoading: _isUpdating && task.status != AppConstants.taskInProgress,
                        onPressed: () => _updateStatus(AppConstants.taskInProgress),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomButton(
                        text: 'Selesai',
                        height: 42,
                        isOutlined: task.status != AppConstants.taskCompleted,
                        backgroundColor: AppColors.success,
                        isLoading: _isUpdating && task.status != AppConstants.taskCompleted,
                        onPressed: () => _updateStatus(AppConstants.taskCompleted),
                      ),
                    ),
                  ],
                ),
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

  Widget _buildRow({required IconData icon, required String label, required String value}) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }
}
