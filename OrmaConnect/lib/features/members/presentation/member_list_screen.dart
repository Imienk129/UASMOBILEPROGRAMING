import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/empty_state_widget.dart';
import 'package:organa/core/widgets/loading_skeleton.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/user_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class MemberListScreen extends ConsumerStatefulWidget {
  const MemberListScreen({super.key});

  @override
  ConsumerState<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends ConsumerState<MemberListScreen> {
  String _searchQuery = '';
  String _selectedRole = 'all';

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Daftar Anggota Organisasi'),
      ),
      body: Column(
        children: [
          // Search & Filter
          Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.surface,
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Cari nama, email, atau jabatan...',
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
                      _buildRoleFilter('all', 'Semua'),
                      const SizedBox(width: 8),
                      _buildRoleFilter('ketua', 'Ketua'),
                      const SizedBox(width: 8),
                      _buildRoleFilter('pengurus', 'Pengurus'),
                      const SizedBox(width: 8),
                      _buildRoleFilter('anggota', 'Anggota'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Member List
          Expanded(
            child: membersAsync.when(
              data: (members) {
                final filtered = members.where((m) {
                  final matchesSearch = m.name.toLowerCase().contains(_searchQuery) ||
                      m.email.toLowerCase().contains(_searchQuery) ||
                      m.position.toLowerCase().contains(_searchQuery);
                  final matchesRole =
                      _selectedRole == 'all' || m.role.toLowerCase() == _selectedRole;
                  return matchesSearch && matchesRole;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.person_search,
                    title: 'Anggota Tidak Ditemukan',
                    message: _searchQuery.isNotEmpty
                        ? 'Tidak ada anggota yang cocok dengan "$_searchQuery".'
                        : 'Belum ada anggota yang terdaftar.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return _buildMemberCard(item);
                  },
                );
              },
              loading: () => ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 5,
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

  Widget _buildRoleFilter(String roleKey, String label) {
    final isSelected = _selectedRole == roleKey;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedRole = roleKey),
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

  Widget _buildMemberCard(UserModel member) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppColors.surfaceSubtle,
          child: Text(
            member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
          ),
        ),
        title: Text(
          member.name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              member.position.isNotEmpty ? member.position : 'Anggota',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              member.email,
              style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            StatusBadge.forRole(member.role),
            const SizedBox(height: 4),
            StatusBadge.forAccountStatus(member.isActive),
          ],
        ),
        onTap: () => context.push('/members/${member.uid}'),
      ),
    );
  }
}
