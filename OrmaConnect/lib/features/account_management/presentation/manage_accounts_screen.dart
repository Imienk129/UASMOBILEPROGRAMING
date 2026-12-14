import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/empty_state_widget.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/user_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class ManageAccountsScreen extends ConsumerStatefulWidget {
  const ManageAccountsScreen({super.key});

  @override
  ConsumerState<ManageAccountsScreen> createState() => _ManageAccountsScreenState();
}

class _ManageAccountsScreenState extends ConsumerState<ManageAccountsScreen> {
  String _searchQuery = '';

  Future<void> _toggleStatus(UserModel user) async {
    final newStatus = !user.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(newStatus ? 'Aktivasi Akun' : 'Nonaktifkan Akun'),
        content: Text(
          newStatus
              ? 'Apakah Anda yakin ingin mengaktifkan kembali akun ${user.name}?'
              : 'Apakah Anda yakin ingin menonaktifkan akun ${user.name}? Pengguna tidak akan dapat masuk ke aplikasi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: newStatus ? AppColors.success : AppColors.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(newStatus ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(memberRepositoryProvider).toggleUserStatus(user.uid, newStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status akun ${user.name} berhasil diubah.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengubah status: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Kelola Akun Pengguna'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/manage-accounts/create'),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text('Tambah Akun Baru', style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.surface,
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Cari akun nama atau email...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: membersAsync.when(
              data: (users) {
                final filtered = users.where((u) {
                  return u.name.toLowerCase().contains(_searchQuery) ||
                      u.email.toLowerCase().contains(_searchQuery);
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.manage_accounts,
                    title: 'Tidak Ada Akun',
                    message: 'Belum ada akun yang sesuai dengan pencarian.',
                    buttonText: 'Buat Akun Sekarang',
                    onButtonPressed: () => context.push('/manage-accounts/create'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return _buildAccountItem(item);
                  },
                );
              },
              loading: () => ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 4,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoadingSkeleton(width: double.infinity, height: 75),
                ),
              ),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountItem(UserModel user) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: user.isActive ? AppColors.surfaceSubtle : AppColors.errorBackground,
          child: Text(
            user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: user.isActive ? AppColors.primary : AppColors.error,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                user.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            StatusBadge.forRole(user.role),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(user.email, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(
              user.position.isEmpty ? 'Belum ada jabatan spesifik' : user.position,
              style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
          ],
        ),
        trailing: user.isKetua
            ? const Tooltip(
                message: 'Akun Ketua Utama',
                child: Icon(Icons.shield, color: AppColors.roleKetua),
              )
            : IconButton(
                icon: Icon(
                  user.isActive ? Icons.toggle_on : Icons.toggle_off,
                  size: 32,
                  color: user.isActive ? AppColors.success : AppColors.error,
                ),
                tooltip: user.isActive ? 'Nonaktifkan Akun' : 'Aktifkan Akun',
                onPressed: () => _toggleStatus(user),
              ),
      ),
    );
  }
}
