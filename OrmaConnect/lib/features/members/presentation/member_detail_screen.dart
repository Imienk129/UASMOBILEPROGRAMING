import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/widgets/status_badge.dart';
import 'package:organa/shared/models/user_model.dart';
import 'package:organa/shared/providers/app_providers.dart';

class MemberDetailScreen extends ConsumerWidget {
  final String uid;

  const MemberDetailScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(membersStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Profil Anggota'),
      ),
      body: membersAsync.when(
        data: (members) {
          final member = members.firstWhere(
            (m) => m.uid == uid,
            orElse: () => UserModel(
              uid: '',
              name: 'Tidak Ditemukan',
              email: '',
              phone: '',
              role: 'anggota',
              position: '',
              isActive: false,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

          if (member.uid.isEmpty) {
            return const Center(child: Text('Data anggota tidak ditemukan.'));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Profile Header Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: AppColors.primaryLight.withValues(alpha: 0.15),
                        child: Text(
                          member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        member.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        member.position.isNotEmpty ? member.position : 'Anggota Organisasi',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          StatusBadge.forRole(member.role),
                          const SizedBox(width: 8),
                          StatusBadge.forAccountStatus(member.isActive),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                // Contact Details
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
                        'Informasi Kontak',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      _buildContactRow(
                        icon: Icons.email_outlined,
                        label: 'Email Terdaftar',
                        value: member.email,
                      ),
                      const Divider(height: 24),
                      _buildContactRow(
                        icon: Icons.phone_outlined,
                        label: 'Nomor WhatsApp / Telepon',
                        value: member.phone.isEmpty ? 'Belum dicantumkan' : member.phone,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
