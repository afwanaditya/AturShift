import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import '../paket_card.dart';

class _LanggananData {
  const _LanggananData({
    required this.company,
    required this.anggota,
    required this.undangan,
  });

  final Company company;
  final int anggota;
  final int undangan;

  int get terpakai => anggota + undangan;
}

/// Paket langganan perusahaan (simulasi, tanpa pembayaran).
class LanggananPage extends StatefulWidget {
  const LanggananPage({super.key, this.company});

  /// Data awal dari AuthGate; data terbaru tetap dimuat ulang.
  final Company? company;

  @override
  State<LanggananPage> createState() => _LanggananPageState();
}

class _LanggananPageState extends State<LanggananPage> {
  late Future<_LanggananData> _future;
  String? _changing;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_LanggananData> _load() async {
    final res = await Future.wait<Object?>([
      Repo.getMyCompany(),
      Repo.profiles(),
      Repo.invites(),
    ]);
    final company = res[0] as Company?;
    if (company == null) {
      throw Exception('Data perusahaan tidak ditemukan.');
    }
    return _LanggananData(
      company: company,
      anggota: (res[1] as List<Profile>).length,
      undangan: (res[2] as List<EmployeeInvite>).length,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  Future<void> _choose(_LanggananData d, PaketInfo p) async {
    final ok = await confirmDialog(
      context,
      title: 'Pindah ke paket ${p.nama}?',
      message: 'Batas pegawai menjadi ${p.maksPegawai}'
          '${d.terpakai > p.maksPegawai ? ', padahal kuota terpakai saat ini ${d.terpakai}' : ''}. '
          '${p.trial ? 'Paket ini dimulai dengan uji coba 14 hari. ' : ''}'
          'Ini simulasi pembayaran: tidak ada tagihan yang dibuat.',
      confirmLabel: 'Pilih paket',
    );
    if (!ok || !mounted) return;
    setState(() => _changing = p.kode);
    try {
      await Repo.changePlan(p.kode);
      if (!mounted) return;
      showSnack(context, 'Paket diubah ke ${p.nama}.');
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _changing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const PageHeader(
            title: 'Langganan',
            subtitle: 'Paket, status langganan, dan kuota pegawai perusahaanmu.',
            actions: [SimulasiBadge(text: 'Simulasi pembayaran')],
          ),
          const SizedBox(height: 16),
          FutureView<_LanggananData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_LanggananData d) {
    final c = d.company;
    final ratio = c.maksPegawai <= 0 ? 0.0 : (d.terpakai / c.maksPegawai).clamp(0.0, 1.0);
    final penuh = d.terpakai >= c.maksPegawai;
    final (statusBg, statusFg) = switch (c.statusLangganan) {
      'trial' => (const Color(0xFFE0F2FE), const Color(0xFF075985)),
      'berakhir' => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
      _ => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(c.nama, style: Theme.of(context).textTheme.titleLarge),
                  Pill(
                    label: 'Paket ${c.paketLabel}',
                    background: AppColors.soft,
                    foreground: AppColors.primary,
                  ),
                  Pill(label: c.statusLabel, background: statusBg, foreground: statusFg),
                ],
              ),
              const SizedBox(height: 12),
              _infoRow(
                Icons.event_outlined,
                'Berlaku sampai',
                c.berlanggananSampai == null
                    ? 'Tanpa batas waktu'
                    : fmtTanggal(c.berlanggananSampai!),
              ),
              _infoRow(
                Icons.groups_outlined,
                'Kuota terpakai',
                '${d.terpakai} dari ${c.maksPegawai} pegawai',
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: AppColors.background,
                  color: penuh ? AppColors.accent : AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${d.anggota} anggota terdaftar + ${d.undangan} undangan menunggu login pertama'
                '${penuh ? '. Kuota penuh: pilih paket yang lebih besar untuk menambah pegawai.' : ''}',
                style: TextStyle(
                  color: penuh ? const Color(0xFF9A3412) : AppColors.muted,
                  fontSize: 13,
                ),
              ),
              if (c.statusLangganan == 'berakhir') ...[
                const SizedBox(height: 10),
                const Text(
                  'Langganan telah berakhir. Pilih paket untuk mengaktifkannya kembali.',
                  style: TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle('Pilihan paket'),
        PaketGrid(
          children: [
            for (final p in daftarPaket)
              PaketCard(
                paket: p,
                selected: p.kode == c.paket,
                badge: p.kode == c.paket ? 'Paket saat ini' : null,
                action: p.kode == c.paket
                    ? const OutlinedButton(onPressed: null, child: Text('Sedang dipakai'))
                    : FilledButton(
                        onPressed: _changing != null ? null : () => _choose(d, p),
                        child: _changing == p.kode
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Pilih paket'),
                      ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Pembayaran belum diaktifkan: perubahan paket langsung berlaku tanpa tagihan.',
          style: TextStyle(color: AppColors.muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(color: AppColors.muted)),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
