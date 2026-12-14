import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/shared/providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    await Future.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;

    final authUser = ref.read(firebaseAuthProvider).currentUser;
    if (authUser == null) {
      context.go('/login');
      return;
    }

    try {
      final profile = await ref.read(authRepositoryProvider).getUserProfile(authUser.uid);
      if (!mounted) return;

      if (profile == null) {
        context.go('/account-problem', extra: 'Profil pengguna tidak ditemukan di database.');
        return;
      }

      if (!profile.isActive) {
        context.go('/account-problem', extra: 'Akun Anda dinonaktifkan oleh Administrator.');
        return;
      }

      switch (profile.role.toLowerCase()) {
        case 'ketua':
          context.go('/dashboard-ketua');
          break;
        case 'pengurus':
          context.go('/dashboard-pengurus');
          break;
        case 'anggota':
          context.go('/dashboard-anggota');
          break;
        default:
          context.go('/account-problem', extra: 'Role akun (${profile.role}) tidak valid.');
      }
    } catch (e) {
      if (!mounted) return;
      context.go('/account-problem', extra: 'Gagal memverifikasi akun: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.groups_rounded,
                size: 64,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'OrmaConnect',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Digital Student Organization Platform',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 48),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
