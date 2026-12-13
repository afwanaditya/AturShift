import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import 'pola_dialog.dart';

class _JadwalAdminData {
  const _JadwalAdminData({
    required this.pegawai,
    required this.outlets,
    required this.types,
    required this.schedules,
  });

  /// Pegawai aktif non-admin.
  final List<Profile> pegawai;
  final List<Outlet> outlets;
  final List<ShiftType> types;

  /// key: `pegawai_id|yyyy-mm-dd`
  final Map<String, Schedule> schedules;

  Map<String, ShiftType> get typeMap => byId(types, (t) => t.id);

  Schedule? of(String pegawaiId, DateTime d) => schedules['$pegawaiId|${dbDate(d)}'];
}

/// Pilihan dari bottom sheet sel jadwal.
class _CellChoice {
  const _CellChoice.shift(this.shiftTypeId) : delete = false;
  const _CellChoice.libur()
      : shiftTypeId = null,
        delete = false;
  const _CellChoice.hapus()
      : shiftTypeId = null,
        delete = true;

  final String? shiftTypeId;
  final bool delete;
}

/// Penyusunan jadwal shift mingguan oleh admin.
class JadwalShiftPage extends StatefulWidget {
  const JadwalShiftPage({super.key});

  @override
  State<JadwalShiftPage> createState() => _JadwalShiftPageState();
}

class _JadwalShiftPageState extends State<JadwalShiftPage> {
  DateTime _weekStart = startOfWeek(today());
  String? _outletId; // null = semua outlet
  late Future<_JadwalAdminData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_JadwalAdminData> _load() async {
    final from = _weekStart;
    final res = await Future.wait<Object>([
      Repo.profiles(),
      Repo.outlets(),
      Repo.shiftTypes(),
      Repo.schedules(from, addDays(from, 6)),
    ]);
    final pegawai = (res[0] as List<Profile>).where((p) => p.aktif && !p.isAdmin).toList()
      ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    return _JadwalAdminData(
      pegawai: pegawai,
      outlets: res[1] as List<Outlet>,
      types: res[2] as List<ShiftType>,
      schedules: {
        for (final s in res[3] as List<Schedule>) '${s.pegawaiId}|${dbDate(s.tanggal)}': s,
      },
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  void _changeWeek(DateTime start) {
    setState(() {
      _weekStart = start;
      _future = _load();
    });
  }

  List<Profile> _filtered(_JadwalAdminData d) =>
      _outletId == null ? d.pegawai : d.pegawai.where((p) => p.outletId == _outletId).toList();

  Future<void> _editCell(_JadwalAdminData d, Profile p, DateTime date) async {
    final current = d.of(p.id, date);
    final choice = await showModalBottomSheet<_CellChoice>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(p.displayName, style: Theme.of(ctx).textTheme.titleLarge),
              Text(fmtTanggalLengkap(date), style: const TextStyle(color: AppColors.muted)),
              if (current != null && current.isCuti)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE7F3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Pegawai ini sedang cuti pada tanggal tersebut. Memilih shift akan menimpa status cuti.',
                    style: TextStyle(color: Color(0xFF9D174D)),
                  ),
                ),
              const SizedBox(height: 12),
              for (final t in d.types)
                ListTile(
                  leading: ShiftChip.shift(t),
                  title: Text(t.jamLabel),
                  trailing: current != null && current.isKerja && current.shiftTypeId == t.id
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, _CellChoice.shift(t.id)),
                ),
              ListTile(
                leading: ShiftChip.libur(),
                title: const Text('Tidak bekerja'),
                trailing: current != null && current.isLibur
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, const _CellChoice.libur()),
              ),
              if (current != null) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Color(0xFFB91C1C)),
                  title: const Text(
                    'Hapus jadwal',
                    style: TextStyle(color: Color(0xFFB91C1C)),
                  ),
                  onTap: () => Navigator.pop(ctx, const _CellChoice.hapus()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    try {
      if (choice.delete) {
        await Repo.deleteSchedule(p.id, date);
      } else {
        await Repo.upsertSchedules([
          Repo.scheduleRow(pegawaiId: p.id, tanggal: date, shiftTypeId: choice.shiftTypeId),
        ]);
      }
      if (!mounted) return;
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _openPola(_JadwalAdminData d) async {
    final written = await showDialog<int>(
      context: context,
      builder: (_) => PolaDialog(
        pegawai: _filtered(d),
        types: d.types,
        initialRange: DateTimeRange(start: _weekStart, end: addDays(_weekStart, 6)),
      ),
    );
    if (written != null && mounted) {
      showSnack(context, 'Pola diterapkan: $written jadwal disimpan.');
      _refresh();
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
            title: 'Jadwal Shift',
            subtitle: 'Ketuk sel untuk mengatur shift. Gunakan pola berulang untuk mengisi banyak hari sekaligus.',
          ),
          const SizedBox(height: 16),
          FutureView<_JadwalAdminData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_JadwalAdminData d) {
    final validOutlet = d.outlets.any((o) => o.id == _outletId) ? _outletId : null;
    final rows = _filtered(d);
    final types = d.typeMap;
    final t = today();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            WeekNavigator(weekStart: _weekStart, onChanged: _changeWeek),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                key: ValueKey('outlet-$validOutlet'),
                initialValue: validOutlet,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Outlet',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Semua outlet')),
                  for (final o in d.outlets)
                    DropdownMenuItem<String?>(value: o.id, child: Text(o.nama)),
                ],
                onChanged: (v) => setState(() => _outletId = v),
              ),
            ),
            FilledButton.icon(
              onPressed: rows.isEmpty || d.types.isEmpty ? null : () => _openPola(d),
              icon: const Icon(Icons.auto_awesome_motion_outlined),
              label: const Text('Isi pola berulang'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final ty in d.types) ShiftChip.shift(ty, dense: true),
            ShiftChip.libur(dense: true),
            ShiftChip.cuti(dense: true),
            ShiftChip.empty(dense: true),
          ],
        ),
        const SizedBox(height: 16),
        if (rows.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.groups_outlined,
              title: 'Belum ada pegawai aktif',
              message: 'Pegawai aktif (bukan admin) pada outlet ini akan tampil sebagai baris jadwal.',
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 12,
                horizontalMargin: 16,
                headingRowHeight: 56,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 60,
                headingRowColor: WidgetStateProperty.all(AppColors.background),
                columns: [
                  const DataColumn(
                    label: Text('Pegawai', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  for (var i = 0; i < 7; i++)
                    DataColumn(
                      label: Builder(builder: (context) {
                        final date = addDays(_weekStart, i);
                        final isToday = isSameDay(date, t);
                        final color = isToday ? AppColors.primary : AppColors.dark;
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              fmtHariPendek(date),
                              style: TextStyle(color: color, fontSize: 12),
                            ),
                            Text(
                              fmtTanggalPendek(date),
                              style: TextStyle(color: color, fontWeight: FontWeight.w700),
                            ),
                          ],
                        );
                      }),
                    ),
                ],
                rows: [
                  for (final p in rows)
                    DataRow(
                      cells: [
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 140, maxWidth: 200),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                if (p.jabatan != null && p.jabatan!.isNotEmpty)
                                  Text(
                                    p.jabatan!,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        for (var i = 0; i < 7; i++)
                          DataCell(
                            Center(
                              child: Tooltip(
                                message: scheduleTimeLabel(
                                  d.of(p.id, addDays(_weekStart, i)),
                                  types,
                                ),
                                child: ShiftChip.fromSchedule(
                                  d.of(p.id, addDays(_weekStart, i)),
                                  types,
                                  dense: true,
                                ),
                              ),
                            ),
                            onTap: () => _editCell(d, p, addDays(_weekStart, i)),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
