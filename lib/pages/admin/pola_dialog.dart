import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

/// Dialog "Isi pola berulang".
///
/// Pola (mis. Pagi, Pagi, Siang, Libur) diulang sepanjang rentang tanggal
/// untuk setiap pegawai terpilih, lalu di-upsert sekaligus. Hari yang sudah
/// berstatus cuti tidak ditimpa. Mengembalikan jumlah baris yang disimpan.
class PolaDialog extends StatefulWidget {
  const PolaDialog({
    super.key,
    required this.pegawai,
    required this.types,
    required this.initialRange,
  });

  final List<Profile> pegawai;
  final List<ShiftType> types;
  final DateTimeRange initialRange;

  @override
  State<PolaDialog> createState() => _PolaDialogState();
}

class _PolaDialogState extends State<PolaDialog> {
  late final Set<String> _selected = widget.pegawai.map((p) => p.id).toSet();
  late DateTimeRange _range = widget.initialRange;

  /// Langkah pola: id shift, atau null untuk Libur.
  final List<String?> _pattern = [];
  bool _saving = false;

  Map<String, ShiftType> get _types => byId(widget.types, (t) => t.id);

  bool get _allSelected => _selected.length == widget.pegawai.length;

  int get _days => daysBetween(_range.start, _range.end) + 1;

  Future<void> _pickRange() async {
    final t = today();
    final picked = await pickDateRange(
      context,
      initial: _range,
      firstDate: addDays(t, -60),
      lastDate: addDays(t, 366),
      helpText: 'Rentang tanggal pola',
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _apply() async {
    if (_selected.isEmpty || _pattern.isEmpty) return;
    setState(() => _saving = true);
    try {
      final start = dateOnly(_range.start);
      final end = dateOnly(_range.end);
      final ids = _selected.toList();

      // Hari cuti tidak boleh ditimpa.
      final cuti = await Repo.schedules(start, end, pegawaiIds: ids, status: 'cuti');
      final cutiKeys = {for (final s in cuti) '${s.pegawaiId}|${dbDate(s.tanggal)}'};

      final rows = <Map<String, dynamic>>[];
      for (final id in ids) {
        for (var i = 0; i < _days; i++) {
          final date = addDays(start, i);
          if (cutiKeys.contains('$id|${dbDate(date)}')) continue;
          rows.add(Repo.scheduleRow(
            pegawaiId: id,
            tanggal: date,
            shiftTypeId: _pattern[i % _pattern.length],
          ));
        }
      }
      await Repo.upsertSchedules(rows);
      if (mounted) Navigator.pop(context, rows.length);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  Widget _stepChip(String? id, {bool dense = false}) {
    if (id == null) return ShiftChip.libur(dense: dense);
    return ShiftChip.shift(_types[id], dense: dense);
  }

  @override
  Widget build(BuildContext context) {
    final total = _selected.length * _days;
    return AlertDialog(
      title: const Text('Isi pola berulang'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Pegawai
              Row(
                children: [
                  const Expanded(
                    child: Text('1. Pegawai', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              if (_allSelected) {
                                _selected.clear();
                              } else {
                                _selected.addAll(widget.pegawai.map((p) => p.id));
                              }
                            }),
                    child: Text(_allSelected ? 'Kosongkan' : 'Pilih semua'),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in widget.pegawai)
                    FilterChip(
                      label: Text(p.displayName),
                      selected: _selected.contains(p.id),
                      onSelected: _saving
                          ? null
                          : (v) => setState(() {
                                if (v) {
                                  _selected.add(p.id);
                                } else {
                                  _selected.remove(p.id);
                                }
                              }),
                    ),
                ],
              ),
              const SizedBox(height: 20),

              // 2. Rentang tanggal
              const Text('2. Rentang tanggal', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              RangeField(
                label: 'Tanggal',
                range: _range,
                onTap: _saving ? null : _pickRange,
              ),
              const SizedBox(height: 20),

              // 3. Pola
              const Text('3. Urutan pola', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Tambahkan langkah sesuai urutan. Pola diulang dari hari pertama rentang.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in widget.types)
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(t.nama),
                      onPressed: _saving ? null : () => setState(() => _pattern.add(t.id)),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Libur'),
                    onPressed: _saving ? null : () => setState(() => _pattern.add(null)),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.backspace_outlined, size: 16),
                    label: const Text('Hapus langkah terakhir'),
                    onPressed: _saving || _pattern.isEmpty
                        ? null
                        : () => setState(() => _pattern.removeLast()),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: _pattern.isEmpty
                    ? const Text(
                        'Belum ada langkah. Contoh: Pagi, Pagi, Siang, Siang, Malam, Libur.',
                        style: TextStyle(color: AppColors.muted),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (var i = 0; i < _pattern.length; i++)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${i + 1}.',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                ),
                                const SizedBox(width: 2),
                                _stepChip(_pattern[i], dense: true),
                              ],
                            ),
                        ],
                      ),
              ),
              if (_pattern.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Pratinjau 7 hari pertama',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < (_days < 7 ? _days : 7); i++)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${fmtHariPendek(addDays(_range.start, i))} ${addDays(_range.start, i).day}',
                            style: const TextStyle(color: AppColors.muted, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          _stepChip(_pattern[i % _pattern.length], dense: true),
                        ],
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                '${_selected.length} pegawai × $_days hari = $total jadwal. '
                'Jadwal yang sudah ada akan ditimpa, kecuali hari cuti.',
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving || _selected.isEmpty || _pattern.isEmpty ? null : _apply,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Terapkan pola'),
        ),
      ],
    );
  }
}
