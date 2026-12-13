import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  /// null = tidak sedang memproses; 'masuk' | 'daftar' = tombol yang ditekan.
  String? _loading;

  Future<void> _signIn({required bool daftar}) async {
    setState(() => _loading = daftar ? 'daftar' : 'masuk');
    try {
      // Niat pengguna dibawa lewat URL redirect: ?mode=daftar untuk
      // pendaftaran perusahaan, alamat biasa untuk masuk.
      // Aplikasi berada di /app/ (halaman utama "/" adalah landing).
      final appUrl = '${Uri.base.origin}/app/';
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? (daftar ? '$appUrl?mode=daftar' : appUrl) : null,
      );
    } on AuthException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Gagal masuk: $message')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/logo.png', height: 56, fit: BoxFit.contain),
                  const SizedBox(height: 24),
                  Text(
                    'Selamat datang',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Atur shift, cuti, dan jam kerja dalam satu aplikasi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 28),
                  _OptionCard(
                    icon: Icons.login,
                    title: 'Masuk',
                    description: 'Untuk pegawai dan HRD yang sudah terdaftar.',
                    button: FilledButton.icon(
                      onPressed: _loading != null ? null : () => _signIn(daftar: false),
                      icon: _loading == 'masuk' ? const _Spinner() : const Icon(Icons.login),
                      label: const Text('Masuk dengan Google'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _OptionCard(
                    icon: Icons.add_business_outlined,
                    title: 'Daftarkan perusahaan',
                    description: 'Untuk HRD yang ingin mulai memakai AturShift di perusahaannya.',
                    button: OutlinedButton.icon(
                      onPressed: _loading != null ? null : () => _signIn(daftar: true),
                      icon: _loading == 'daftar'
                          ? const _Spinner(color: AppColors.primary)
                          : const Icon(Icons.business_outlined),
                      label: const Text('Daftar dengan Google'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 18, color: AppColors.muted),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pegawai tidak perlu mendaftar sendiri. HRD perusahaanmu yang '
                          'mendaftarkan emailmu, lalu kamu cukup pilih Masuk dengan akun '
                          'Google tersebut.',
                          style: TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  if (!AppConfig.isConfigured) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1EC),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Publishable key Supabase belum diisi di lib/config.dart.',
                        style: TextStyle(color: Color(0xFF9A3412)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.button,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(description, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 12),
          button,
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner({this.color = Colors.white});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}
