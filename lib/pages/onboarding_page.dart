import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repo.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'paket_card.dart';

/// Pendaftaran perusahaan baru oleh calon HRD.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.email,
    required this.onCreated,
    this.onCancel,
  });

  final String email;

  /// Dipanggil setelah perusahaan berhasil dibuat (muat ulang akun).
  final VoidCallback onCreated;

  /// Kembali ke halaman sebelumnya (null = sembunyikan tombol).
  final VoidCallback? onCancel;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _outlet = TextEditingController(text: 'Kantor Pusat');
  String _paket = 'gratis';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nama.dispose();
    _outlet.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Repo.registerCompany(
        nama: _nama.text.trim(),
        outlet: _outlet.text.trim(),
        paket: _paket,
      );
      if (!mounted) return;
      showSnack(context, 'Perusahaan ${_nama.text.trim()} berhasil dibuat.');
      widget.onCreated();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle(),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : () => Supabase.instance.client.auth.signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, maxWidth: 760),
          children: [
            Text(
              'Daftarkan perusahaan',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Kamu akan menjadi HRD/admin perusahaan ini dengan akun ${widget.email}.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nama,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama perusahaan',
                hintText: 'Contoh: Kopi Senja',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama perusahaan wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _outlet,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama outlet pertama',
                helperText: 'Outlet lain bisa ditambahkan nanti di menu Data Pegawai.',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama outlet wajib diisi' : null,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pilih paket',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                const SimulasiBadge(),
              ],
            ),
            const SizedBox(height: 10),
            PaketGrid(
              children: [
                for (final p in daftarPaket)
                  PaketCard(
                    paket: p,
                    selected: _paket == p.kode,
                    onTap: _saving ? null : () => setState(() => _paket = p.kode),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFF991B1B)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFF991B1B)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.rocket_launch_outlined),
              label: const Text('Buat perusahaan'),
            ),
            if (widget.onCancel != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _saving ? null : widget.onCancel,
                child: const Text('Kembali'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
