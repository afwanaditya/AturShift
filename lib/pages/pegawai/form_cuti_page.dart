import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

/// Form pengajuan cuti. Mengembalikan `true` lewat Navigator bila terkirim.
class FormCutiPage extends StatefulWidget {
  const FormCutiPage({super.key, required this.profile});

  final Profile profile;

  @override
  State<FormCutiPage> createState() => _FormCutiPageState();
}

class _FormCutiPageState extends State<FormCutiPage> {
  final _formKey = GlobalKey<FormState>();
  final _alasan = TextEditingController();
  String _jenis = 'tahunan';
  DateTimeRange? _range;
  bool _saving = false;

  late Future<_SaldoInfo> _saldo;

  @override
  void initState() {
    super.initState();
    _saldo = _loadSaldo(today().year);
  }

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  /// Sisa saldo tahun [tahun], dikurangi cuti tahunan yang masih menunggu.
  Future<_SaldoInfo> _loadSaldo(int tahun) async {
    final id = widget.profile.id;
    final res = await Future.wait<Object>([
      Repo.leaveBalance(id, tahun),
      Repo.leaveRequests(pegawaiId: id),
    ]);
    final balance = res[0] as LeaveBalance;
    final requests = res[1] as List<LeaveRequest>;
    final pendingDays = requests
        .where((r) => r.isMenunggu && r.jenis == 'tahunan' && r.tanggalMulai.year == tahun)
        .fold<int>(0, (sum, r) => sum + r.jumlahHari);
    return _SaldoInfo(balance: balance, pendingDays: pendingDays, requests: requests);
  }

  Future<void> _pickRange() async {
    final t = today();
    final picked = await pickDateRange(
      context,
      initial: _range,
      firstDate: addDays(t, -30),
      lastDate: addDays(t, 365),
      helpText: 'Pilih tanggal cuti',
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final range = _range;
    if (range == null) {
      showSnack(context, 'Pilih tanggal cuti terlebih dahulu.', error: true);
      return;
    }
    final mulai = dateOnly(range.start);
    final selesai = dateOnly(range.end);
    final hari = daysBetween(mulai, selesai) + 1;

    setState(() => _saving = true);
    try {
      final info = await _loadSaldo(mulai.year);

      // Tidak boleh bertumpuk dengan cuti lain yang menunggu / disetujui.
      final overlap = info.requests.any((r) =>
          (r.status == statusMenunggu || r.status == statusDisetujui) &&
          daysBetween(r.tanggalMulai, selesai) >= 0 &&
          daysBetween(mulai, r.tanggalSelesai) >= 0);
      if (overlap) {
        throw Exception(
          'Tanggal tersebut bertumpuk dengan pengajuan cuti lain yang masih menunggu atau sudah disetujui.',
        );
      }

      if (_jenis == 'tahunan' && hari > info.sisaEfektif) {
        throw Exception(
          'Cuti tahunan melebihi sisa saldo. Kamu mengajukan $hari hari, '
          'sisa saldo ${mulai.year} tinggal ${info.sisaEfektif} hari'
          '${info.pendingDays > 0 ? ' (sudah dikurangi ${info.pendingDays} hari yang masih menunggu)' : ''}.',
        );
      }

      final alasan = _alasan.text.trim();
      await Repo.createLeaveRequest(
        jenis: _jenis,
        mulai: mulai,
        selesai: selesai,
        alasan: alasan.isEmpty ? null : alasan,
      );
      if (!mounted) return;
      showSnack(context, 'Pengajuan cuti terkirim. Menunggu persetujuan admin.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan cuti')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: pagePadding(context, maxWidth: 560),
          children: [
            FutureBuilder<_SaldoInfo>(
              future: _saldo,
              builder: (context, snap) {
                final info = snap.data;
                return AppCard(
                  color: AppColors.soft,
                  borderColor: AppColors.soft,
                  child: Row(
                    children: [
                      const Icon(Icons.beach_access_outlined, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: info == null
                            ? Text(
                                snap.hasError
                                    ? 'Saldo cuti gagal dimuat.'
                                    : 'Memuat saldo cuti...',
                              )
                            : Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Sisa cuti tahunan ${info.balance.tahun}: ',
                                    ),
                                    TextSpan(
                                      text: '${info.balance.sisa} dari ${info.balance.jatah} hari',
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    if (info.pendingDays > 0)
                                      TextSpan(
                                        text: '\n${info.pendingDays} hari masih menunggu persetujuan',
                                        style: const TextStyle(color: AppColors.muted),
                                      ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _jenis,
              decoration: const InputDecoration(
                labelText: 'Jenis cuti',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'tahunan', child: Text('Cuti tahunan')),
                DropdownMenuItem(value: 'sakit', child: Text('Cuti sakit')),
                DropdownMenuItem(value: 'izin', child: Text('Izin')),
              ],
              onChanged: _saving ? null : (v) => setState(() => _jenis = v ?? 'tahunan'),
            ),
            const SizedBox(height: 16),
            RangeField(
              label: 'Tanggal cuti',
              range: range,
              onTap: _saving ? null : _pickRange,
            ),
            if (_jenis != 'tahunan')
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Cuti sakit dan izin tidak mengurangi saldo cuti tahunan.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _alasan,
              enabled: !_saving,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Alasan',
                hintText: 'Contoh: acara keluarga',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Tuliskan alasan singkat' : null,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_outlined),
              label: const Text('Kirim pengajuan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaldoInfo {
  const _SaldoInfo({
    required this.balance,
    required this.pendingDays,
    required this.requests,
  });

  final LeaveBalance balance;
  final int pendingDays;
  final List<LeaveRequest> requests;

  int get sisaEfektif => balance.sisa - pendingDays;
}
