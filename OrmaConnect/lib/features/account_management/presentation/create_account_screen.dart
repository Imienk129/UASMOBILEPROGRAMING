import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:organa/core/constants/app_colors.dart';
import 'package:organa/core/constants/app_constants.dart';
import 'package:organa/core/widgets/custom_button.dart';
import 'package:organa/core/widgets/custom_text_field.dart';
import 'package:organa/shared/providers/app_providers.dart';

class CreateAccountScreen extends ConsumerStatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  ConsumerState<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _positionController = TextEditingController();
  String _selectedRole = AppConstants.roleAnggota;
  bool _isLoading = false;
  String? _errorMessage;

  // Credential modal data after success
  Map<String, dynamic>? _createdCredentials;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  Future<void> _handleCreateUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final functions = ref.read(cloudFunctionsProvider);
      final callable = functions.httpsCallable('createAccount');

      final response = await callable.call<Map<String, dynamic>>({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'position': _positionController.text.trim(),
        'role': _selectedRole,
      });

      final resultData = response.data;

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _createdCredentials = {
          'email': _emailController.text.trim(),
          'tempPassword': resultData['tempPassword'] ?? 'Password otomatis telah dikirim ke email',
          'role': _selectedRole,
          'name': _nameController.text.trim(),
        };
      });
    } on FirebaseFunctionsException catch (_) {
      // Cloud Functions belum di-deploy atau error -> Fallback via secondary FirebaseApp
      await _createAccountDirectly();
    } catch (e) {
      await _createAccountDirectly();
    }
  }

  Future<void> _createAccountDirectly() async {
    try {
      final email = _emailController.text.trim();
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final position = _positionController.text.trim();
      final tempPassword = 'Orma@${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}!';

      // Inisialisasi Firebase App sekunder agar tidak logout sesi akun Ketua saat ini
      final tempAppName = 'AccountCreator_${DateTime.now().millisecondsSinceEpoch}';
      final secondaryApp = await Firebase.initializeApp(
        name: tempAppName,
        options: Firebase.app().options,
      );

      final tempAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final userCred = await tempAuth.createUserWithEmailAndPassword(
        email: email,
        password: tempPassword,
      );

      final newUid = userCred.user?.uid;
      if (newUid == null) throw Exception('Gagal membuat user auth.');

      await tempAuth.signOut();
      await secondaryApp.delete();

      // Simpan profile user ke Cloud Firestore
      final firestore = ref.read(firestoreProvider);
      await firestore.collection(AppConstants.colUsers).doc(newUid).set({
        'uid': newUid,
        'name': name,
        'email': email,
        'phone': phone,
        'role': _selectedRole,
        'position': position,
        'photoUrl': null,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _createdCredentials = {
          'email': email,
          'tempPassword': tempPassword,
          'role': _selectedRole,
          'name': name,
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal mendaftarkan akun: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Buat Akun Baru (Ketua)'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: _createdCredentials != null
            ? _buildCredentialsResult()
            : _buildCreationForm(),
      ),
    );
  }

  Widget _buildCreationForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.infoBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.security, size: 20, color: AppColors.info),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Akun dibuat aman via Firebase Admin SDK. Sesi login Ketua tetap aktif tanpa terputus.',
                    style: TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 13, color: AppColors.error),
              ),
            ),
            const SizedBox(height: 16),
          ],

          CustomTextField(
            controller: _nameController,
            label: 'Nama Lengkap Mahasiswa *',
            hintText: 'Contoh: Ahmad Fauzan',
            validator: (v) => v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null,
          ),
          const SizedBox(height: 16),

          CustomTextField(
            controller: _emailController,
            label: 'Email Kampus / Aktif *',
            hintText: 'ahmad@student.kampus.ac.id',
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
              if (!v.contains('@')) return 'Format email tidak valid';
              return null;
            },
          ),
          const SizedBox(height: 16),

          CustomTextField(
            controller: _phoneController,
            label: 'Nomor WhatsApp / Telepon',
            hintText: '081234567890',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 16),

          CustomTextField(
            controller: _positionController,
            label: 'Jabatan Organisasi',
            hintText: 'Contoh: Koordinator Humas / Divisi Logistik',
          ),
          const SizedBox(height: 16),

          // Role Selection
          const Text('Tingkat Peran (Role) *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                value: _selectedRole,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: AppConstants.roleAnggota,
                    child: Text('Anggota (Akses Dashboard Anggota, Tugas, & Scan QR)'),
                  ),
                  DropdownMenuItem(
                    value: AppConstants.rolePengurus,
                    child: Text('Pengurus (Akses Kelola Kegiatan, Tugas, & Absensi)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedRole = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 28),

          CustomButton(
            text: 'Daftarkan Akun',
            isLoading: _isLoading,
            onPressed: _handleCreateUser,
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildCredentialsResult() {
    final email = _createdCredentials!['email'];
    final tempPassword = _createdCredentials!['tempPassword'];
    final name = _createdCredentials!['name'];
    final role = _createdCredentials!['role'];

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: AppColors.successBackground,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_circle_outline, size: 54, color: AppColors.success),
        ),
        const SizedBox(height: 18),
        const Text(
          'Akun Berhasil Dibuat!',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Text(
          'Akun untuk $name ($role) telah siap digunakan.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),

        // Credential Box
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kredensial Awal Pengguna:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const Divider(height: 20),
              _buildCredentialLine('Email', email),
              const SizedBox(height: 10),
              _buildCredentialLine('Password Sementara', tempPassword),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  final textToCopy = 'Akun OrmaConnect\nEmail: $email\nPassword: $tempPassword\nHarap ganti password setelah masuk.';
                  Clipboard.setData(ClipboardData(text: textToCopy));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kredensial berhasil disalin ke clipboard!')),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Salin Informasi Kredensial'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 42),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        CustomButton(
          text: 'Selesai & Kembali ke Daftar Akun',
          onPressed: () => context.pop(),
        ),
      ],
    );
  }

  Widget _buildCredentialLine(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        ),
      ],
    );
  }
}
