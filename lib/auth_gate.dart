import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/repo.dart';
import 'models.dart';
import 'pages/account_pages.dart';
import 'pages/admin_home.dart';
import 'pages/login_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/pegawai_home.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// Niat pengguna saat login, dibaca dari URL ketika aplikasi dibuka.
/// `?mode=daftar` berarti pengguna memilih "Daftarkan perusahaan".
class LaunchIntent {
  LaunchIntent._();

  static bool daftar = false;

  /// Panggil sekali di main() sebelum Supabase mengolah URL redirect.
  static void capture() {
    daftar = Uri.base.queryParameters['mode'] == 'daftar';
  }
}

/// Menentukan halaman yang tampil berdasarkan status login dan akun.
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
        return AccountLoader(
          key: ValueKey(session.user.id),
          userId: session.user.id,
          email: session.user.email ?? '',
        );
      },
    );
  }
}

/// Hasil pemeriksaan akun setelah login.
sealed class _AccountResult {
  const _AccountResult();
}

class _Unregistered extends _AccountResult {
  const _Unregistered(this.email);
  final String email;
}

class _Disabled extends _AccountResult {
  const _Disabled(this.profile);
  final Profile profile;
}

class _Ready extends _AccountResult {
  const _Ready({required this.profile, required this.company, required this.joined});
  final Profile profile;
  final Company? company;
  final bool joined;
}

/// Memanggil resolve_account(), lalu memuat profil dan perusahaan.
class AccountLoader extends StatefulWidget {
  const AccountLoader({super.key, required this.userId, required this.email});

  final String userId;
  final String email;

  @override
  State<AccountLoader> createState() => _AccountLoaderState();
}

class _AccountLoaderState extends State<AccountLoader> {
  late Future<_AccountResult> _future;
  bool _onboarding = LaunchIntent.daftar;
  bool _welcomeShown = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AccountResult> _load() async {
    final account = await Repo.resolveAccount();
    if (account.isUnregistered) {
      return _Unregistered(account.email ?? widget.email);
    }

    final profile = await Repo.profile(widget.userId);
    if (profile == null || profile.companyId == null) {
      // Belum (atau tidak lagi) terikat perusahaan mana pun.
      return _Unregistered(account.email ?? widget.email);
    }
    if (!profile.aktif) return _Disabled(profile);

    final company = await Repo.company(profile.companyId!);
    return _Ready(profile: profile, company: company, joined: account.isJoined);
  }

  void _retry() {
    setState(() {
      _onboarding = false;
      _future = _load();
    });
  }

  void _showWelcome(Company? company) {
    if (_welcomeShown) return;
    _welcomeShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.celebration_outlined, color: AppColors.primary, size: 36),
          title: Text('Selamat bergabung di ${company?.nama ?? 'perusahaanmu'}'),
          content: const Text(
            'Akunmu sudah aktif. Jadwal, pengajuan, dan absensi bisa kamu akses dari menu di aplikasi.',
            textAlign: TextAlign.center,
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Mulai'),
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AccountResult>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return AccountErrorPage(
            message: errorText(snapshot.error!),
            onRetry: _retry,
          );
        }
        final result = snapshot.data!;
        switch (result) {
          case _Unregistered(:final email):
            if (_onboarding) {
              return OnboardingPage(
                email: email,
                onCreated: _retry,
                onCancel: () => setState(() => _onboarding = false),
              );
            }
            return UnregisteredPage(
              email: email,
              onRegisterCompany: () => setState(() => _onboarding = true),
              onRetry: _retry,
            );
          case _Disabled():
            return const DisabledPage();
          case _Ready(:final profile, :final company, :final joined):
            if (joined) _showWelcome(company);
            return profile.isAdmin
                ? AdminHome(profile: profile, company: company)
                : PegawaiHome(profile: profile, company: company);
        }
      },
    );
  }
}
