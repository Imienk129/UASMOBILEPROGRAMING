import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/empty_state_widget.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/task_model.dart';
import 'package:organa/shared/providers/app_providers.dart';


class TaskListScreen extends ConsumerStatefulWidget {
  const TaskListScreen({super.key});

  @override
  ConsumerState<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends ConsumerState<TaskListScreen> {
  String _searchQuery = '';
  String _selectedStatus = 'all';

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.value;
    final isAnggota = user?.isAnggota == true;

    // Anggota sees personal tasks, Ketua/Pengurus see all tasks
    final tasksAsync = isAnggota
        ? ref.watch(userTasksStreamProvider)
        : ref.watch(allTasksStreamProvider);

    final canCreate = user?.isKetua == true || user?.isPengurus == true;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isAnggota ? 'Tugas Saya' : 'Manajemen Tugas'),
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/tasks/create'),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Buat Tugas', style: TextStyle(color: Colors.white)),
            )
          : null,
      body: Column(
        children: [
          // Filter Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            color: AppColors.surface,
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Cari judul tugas...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'Semua'),
                      const SizedBox(width: 8),
                      _buildFilterChip(AppConstants.taskPending, 'Pending'),
                      const SizedBox(width: 8),
                      _buildFilterChip(AppConstants.taskInProgress, 'Sedang Berjalan'),
                      const SizedBox(width: 8),
                      _buildFilterChip(AppConstants.taskCompleted, 'Selesai'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Task List
          Expanded(
            child: tasksAsync.when(
              data: (tasks) {
                final filtered = tasks.where((t) {
                  final matchesSearch = t.title.toLowerCase().contains(_searchQuery);
                  final matchesFilter =
                      _selectedStatus == 'all' || t.status == _selectedStatus;
                  return matchesSearch && matchesFilter;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.assignment_outlined,
                    title: 'Tidak Ada Tugas',
                    message: _searchQuery.isNotEmpty
                        ? 'Tidak ada tugas yang cocok dengan pencarian.'
                        : 'Belum ada tugas yang perlu dikerjakan.',
                    buttonText: canCreate ? 'Buat Tugas Baru' : null,
                    onButtonPressed: canCreate ? () => context.push('/tasks/create') : null,
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return _buildTaskCard(item);
                  },
                );
              },
              loading: () => ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingSkeleton(width: double.infinity, height: 80),
                ),
              ),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedStatus == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedStatus = key),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: isSelected ? Colors.white : AppColors.textSecondary,
      ),
      backgroundColor: AppColors.surfaceSubtle,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _buildTaskCard(TaskModel task) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final isOverdue = task.deadline.isBefore(DateTime.now()) && !task.isCompleted;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/tasks/${task.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                        color: task.isCompleted ? AppColors.textTertiary : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge.forPriority(task.priority),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                task.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 14,
                        color: isOverdue ? AppColors.error : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Deadline: ${dateFormat.format(task.deadline)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w500,
                          color: isOverdue ? AppColors.error : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  StatusBadge.forTaskStatus(task.status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
