import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'pages/admin_home.dart';
import 'pages/login_page.dart';
import 'pages/pegawai_home.dart';
import 'theme.dart';

/// Menentukan halaman yang tampil berdasarkan status login dan peran.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;

    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? auth.currentSession;
        if (session == null) return const LoginPage();
        return ProfileLoader(
          key: ValueKey(session.user.id),
          userId: session.user.id,
        );
      },
    );
  }
}

/// Memuat profil dari database, lalu mengarahkan ke tampilan admin/pegawai.
class ProfileLoader extends StatefulWidget {
  const ProfileLoader({super.key, required this.userId});

  final String userId;

  @override
  State<ProfileLoader> createState() => _ProfileLoaderState();
}

class _ProfileLoaderState extends State<ProfileLoader> {
  late Future<Profile> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Profile> _load() async {
    final client = Supabase.instance.client;
    // Profil dibuat oleh trigger database saat pertama login,
    // jadi dicoba beberapa kali jika belum tersedia.
    for (var i = 0; i < 5; i++) {
      final row = await client
          .from('profiles')
          .select()
          .eq('id', widget.userId)
          .maybeSingle();
      if (row != null) return Profile.fromMap(row);
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    throw Exception(
      'Profil belum tersedia. Pastikan file SQL setup sudah dijalankan di Supabase.',
    );
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Profile>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _ErrorView(
            message: snapshot.error.toString(),
            onRetry: _retry,
          );
        }
        final profile = snapshot.data!;
        return profile.isAdmin
            ? AdminHome(profile: profile)
            : PegawaiHome(profile: profile);
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppColors.accent),
                const SizedBox(height: 16),
                Text(
                  'Gagal memuat profil',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                  child: const Text('Keluar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
