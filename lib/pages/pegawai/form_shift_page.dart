import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

/// Nilai pilihan "Libur" pada form ubah shift.
const _libur = '__libur__';

class _FormData {
  const _FormData({required this.types, required this.rekan});

  final List<ShiftType> types;
  final List<Profile> rekan;
}

/// Form pengajuan ubah shift / tukar shift dalam satu halaman.
/// Mengembalikan `true` lewat Navigator bila terkirim.
class FormShiftPage extends StatefulWidget {
  const FormShiftPage({
    super.key,
    required this.profile,
    this.initialJenis = 'ubah',
    this.initialRekanId,
    this.initialDate,
  });

  final Profile profile;

  /// 'ubah' | 'tukar'
  final String initialJenis;
  final String? initialRekanId;
  final DateTime? initialDate;

  @override
  State<FormShiftPage> createState() => _FormShiftPageState();
}

class _FormShiftPageState extends State<FormShiftPage> {
  final _alasan = TextEditingController();
  late String _jenis = widget.initialJenis;
  DateTimeRange? _range;
  String? _shiftPilihan; // id shift atau _libur
  String? _rekanId;
  bool _saving = false;
  late Future<_FormData> _future;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDate;
    if (d != null) _range = DateTimeRange(start: dateOnly(d), end: dateOnly(d));
    _rekanId = widget.initialRekanId;
    _future = _load();
  }

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  Future<_FormData> _load() async {
    final res = await Future.wait<Object>([Repo.shiftTypes(), Repo.profiles()]);
    final rekan = (res[1] as List<Profile>)
        .where((p) => p.aktif && !p.isAdmin && p.id != widget.profile.id)
        .toList()
      ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    return _FormData(types: res[0] as List<ShiftType>, rekan: rekan);
  }

  void _retry() => setState(() => _future = _load());

  Future<void> _pickRange() async {
    final t = today();
    final picked = await pickDateRange(
      context,
      initial: _range,
      firstDate: t,
      lastDate: addDays(t, 365),
      helpText: _jenis == 'ubah' ? 'Tanggal ubah shift' : 'Tanggal tukar shift',
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _submit() async {
    final range = _range;
    String? problem;
    if (range == null) {
      problem = 'Pilih tanggal terlebih dahulu.';
    } else if (_jenis == 'ubah' && _shiftPilihan == null) {
      problem = 'Pilih shift baru atau Libur.';
    } else if (_jenis == 'tukar' && _rekanId == null) {
      problem = 'Pilih rekan untuk diajak tukar shift.';
    }
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final alasan = _alasan.text.trim();
      await Repo.createShiftRequest(
        jenis: _jenis,
        mulai: dateOnly(range!.start),
        selesai: dateOnly(range.end),
        shiftTypeIdBaru: _shiftPilihan == _libur ? null : _shiftPilihan,
        rekanId: _rekanId,
        alasan: alasan.isEmpty ? null : alasan,
      );
      if (!mounted) return;
      showSnack(
        context,
        _jenis == 'ubah'
            ? 'Pengajuan ubah shift terkirim. Menunggu persetujuan admin.'
            : 'Ajakan tukar shift terkirim ke rekan. Admin menyetujui setelah rekan setuju.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_jenis == 'ubah' ? 'Ubah shift' : 'Tukar shift')),
      body: ListView(
        padding: pagePadding(context, maxWidth: 560),
        children: [
          FutureView<_FormData>(
            future: _future,
            onRetry: _retry,
            builder: (context, data) => _form(data),
          ),
        ],
      ),
    );
  }

  Widget _form(_FormData d) {
    // Rekan awal yang tidak ada di daftar (mis. nonaktif) diabaikan.
    final rekanValid = d.rekan.any((p) => p.id == _rekanId) ? _rekanId : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'ubah',
              icon: Icon(Icons.edit_calendar_outlined),
              label: Text('Ubah shift'),
            ),
            ButtonSegment(
              value: 'tukar',
              icon: Icon(Icons.swap_horiz),
              label: Text('Tukar shift'),
            ),
          ],
          selected: {_jenis},
          onSelectionChanged: _saving ? null : (s) => setState(() => _jenis = s.first),
        ),
        const SizedBox(height: 8),
        Text(
          _jenis == 'ubah'
              ? 'Minta jadwalmu diganti ke shift lain atau libur, untuk satu atau beberapa hari sekaligus (boleh lintas bulan).'
              : 'Tukar seluruh jadwal pada rentang tanggal dengan rekan. Rekan perlu setuju, lalu admin menyetujui.',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        RangeField(
          label: 'Tanggal',
          range: _range,
          onTap: _saving ? null : _pickRange,
        ),
        const SizedBox(height: 20),
        if (_jenis == 'ubah') ...[
          const Text('Shift baru', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in d.types)
                ChoiceChip(
                  label: Text('${t.nama} · ${t.jamLabel}'),
                  selected: _shiftPilihan == t.id,
                  onSelected: _saving ? null : (_) => setState(() => _shiftPilihan = t.id),
                ),
              ChoiceChip(
                label: const Text('Libur'),
                selected: _shiftPilihan == _libur,
                onSelected: _saving ? null : (_) => setState(() => _shiftPilihan = _libur),
              ),
            ],
          ),
        ] else ...[
          if (d.rekan.isEmpty)
            const EmptyState(
              icon: Icons.groups_outlined,
              title: 'Belum ada rekan aktif',
              message: 'Tukar shift membutuhkan minimal satu pegawai aktif lain.',
            )
          else
            DropdownButtonFormField<String>(
              key: ValueKey('rekan-$rekanValid'),
              initialValue: rekanValid,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Rekan',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final p in d.rekan)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      p.jabatan == null || p.jabatan!.isEmpty
                          ? p.displayName
                          : '${p.displayName} · ${p.jabatan}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _saving ? null : (v) => setState(() => _rekanId = v),
            ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _alasan,
          enabled: !_saving,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(
            labelText: 'Alasan (opsional)',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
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
          label: Text(_jenis == 'ubah' ? 'Kirim pengajuan' : 'Kirim ajakan tukar'),
        ),
      ],
    );
  }
}
