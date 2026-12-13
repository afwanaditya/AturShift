import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';

/// Kerangka kartu di tengah layar untuk halaman status akun.
class _CenteredCard extends StatelessWidget {
  const _CenteredCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _signOut() => Supabase.instance.client.auth.signOut();

Widget _icon(IconData icon, Color color) => Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(icon, color: color, size: 32),
      ),
    );

/// Email Google belum terdaftar di perusahaan mana pun.
class UnregisteredPage extends StatelessWidget {
  const UnregisteredPage({
    super.key,
    required this.email,
    required this.onRegisterCompany,
    required this.onRetry,
  });

  final String email;
  final VoidCallback onRegisterCompany;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _CenteredCard(
      children: [
        _icon(Icons.person_search_outlined, AppColors.accent),
        const SizedBox(height: 20),
        Text(
          'Email belum terdaftar',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.mail_outline, size: 18, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText(
                  email,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Email ini belum terdaftar di perusahaan mana pun. '
          'Minta HRD perusahaanmu mendaftarkan email ini di AturShift, '
          'lalu masuk lagi dengan akun Google yang sama.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Periksa lagi'),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: onRegisterCompany,
          icon: const Icon(Icons.add_business_outlined),
          label: const Text('Daftarkan perusahaan baru'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Keluar / ganti akun'),
        ),
      ],
    );
  }
}

/// Profil ada tetapi dinonaktifkan oleh HRD.
class DisabledPage extends StatelessWidget {
  const DisabledPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _CenteredCard(
      children: [
        _icon(Icons.block_outlined, const Color(0xFFB91C1C)),
        const SizedBox(height: 20),
        Text(
          'Akunmu dinonaktifkan oleh HRD',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        const Text(
          'Kamu tidak bisa mengakses jadwal dan absensi untuk sementara. '
          'Hubungi HRD perusahaanmu bila menurutmu ini keliru.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
        ),
      ],
    );
  }
}

/// Gagal memeriksa akun (jaringan, RPC, dsb.).
class AccountErrorPage extends StatelessWidget {
  const AccountErrorPage({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _CenteredCard(
      children: [
        _icon(Icons.error_outline, AppColors.accent),
        const SizedBox(height: 20),
        Text(
          'Gagal memuat akun',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _signOut, child: const Text('Keluar')),
      ],
    );
  }
}
