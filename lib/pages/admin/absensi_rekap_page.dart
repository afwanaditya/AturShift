import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../utils/rekap.dart';
import '../../widgets/common.dart';
import 'absensi_detail_page.dart';

class _RekapRow {
  const _RekapRow({required this.profile, required this.rekap, required this.wajah});

  final Profile profile;
  final Rekap rekap;
  final bool wajah;
}

class _AdminRekapData {
  const _AdminRekapData({
    required this.pegawai,
    required this.outlets,
    required this.types,
    required this.schedules,
    required this.attendances,
    required this.faceIds,
  });

  /// Pegawai aktif non-admin.
  final List<Profile> pegawai;
  final List<Outlet> outlets;
  final Map<String, ShiftType> types;
  final Map<String, List<Schedule>> schedules; // per pegawai
  final Map<String, List<Attendance>> attendances; // per pegawai
  final Set<String> faceIds;
}

/// Absensi & rekap jam kerja seluruh pegawai per bulan.
class AbsensiRekapPage extends StatefulWidget {
  const AbsensiRekapPage({super.key});

  @override
  State<AbsensiRekapPage> createState() => _AbsensiRekapPageState();
}

class _AbsensiRekapPageState extends State<AbsensiRekapPage> {
  DateTime _month = startOfMonth(today());
  String? _outletId;
  late Future<_AdminRekapData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AdminRekapData> _load() async {
    final from = _month;
    final to = endOfMonth(_month);
    final res = await Future.wait<Object>([
      Repo.profiles(),
      Repo.outlets(),
      Repo.shiftTypes(),
      Repo.schedules(from, to),
      Repo.attendances(from, to),
      Repo.faceRegisteredIds(),
    ]);
    final pegawai = (res[0] as List<Profile>).where((p) => p.aktif && !p.isAdmin).toList()
      ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    final schedules = <String, List<Schedule>>{};
    for (final s in res[3] as List<Schedule>) {
      schedules.putIfAbsent(s.pegawaiId, () => []).add(s);
    }
    final attendances = <String, List<Attendance>>{};
    for (final a in res[4] as List<Attendance>) {
      attendances.putIfAbsent(a.pegawaiId, () => []).add(a);
    }
    return _AdminRekapData(
      pegawai: pegawai,
      outlets: res[1] as List<Outlet>,
      types: byId(res[2] as List<ShiftType>, (t) => t.id),
      schedules: schedules,
      attendances: attendances,
      faceIds: res[5] as Set<String>,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  void _changeMonth(DateTime m) {
    setState(() {
      _month = m;
      _future = _load();
    });
  }

  Future<void> _openDetail(Profile p) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => AbsensiDetailPage(profile: p, month: _month)),
    );
    // Data wajah mungkin di-reset di halaman detail.
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          PageHeader(
            title: 'Absensi & Rekap',
            subtitle: 'Rekap kehadiran dan jam kerja per bulan. Ketuk baris untuk melihat detail dan foto absensi.',
            actions: [
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FutureView<_AdminRekapData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_AdminRekapData d) {
    final validOutlet = d.outlets.any((o) => o.id == _outletId) ? _outletId : null;
    final from = _month;
    final to = endOfMonth(_month);
    final rows = [
      for (final p in d.pegawai)
        if (validOutlet == null || p.outletId == validOutlet)
          _RekapRow(
            profile: p,
            wajah: d.faceIds.contains(p.id),
            rekap: hitungRekap(
              from: from,
              to: to,
              schedules: d.schedules[p.id] ?? const [],
              attendances: d.attendances[p.id] ?? const [],
              types: d.types,
            ),
          ),
    ];

    var hadir = 0, tidakHadir = 0, terlambat = 0;
    var aktual = Duration.zero, lembur = Duration.zero;
    for (final r in rows) {
      hadir += r.rekap.hadir;
      tidakHadir += r.rekap.tidakHadir;
      terlambat += r.rekap.terlambat;
      aktual += r.rekap.aktual;
      lembur += r.rekap.lembur;
    }
    final belumWajah = rows.where((r) => !r.wajah).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MonthNavigator(month: _month, onChanged: _changeMonth),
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
          ],
        ),
        const SizedBox(height: 16),
        StatGrid(
          minTileWidth: 170,
          children: [
            StatTile(icon: Icons.how_to_reg_outlined, label: 'Total hari hadir', value: '$hadir'),
            StatTile(
              icon: Icons.person_off_outlined,
              label: 'Total tidak hadir',
              value: '$tidakHadir',
              color: const Color(0xFFB91C1C),
            ),
            StatTile(
              icon: Icons.running_with_errors_outlined,
              label: 'Total terlambat',
              value: '$terlambat',
              color: AppColors.accent,
            ),
            StatTile(
              icon: Icons.timer_outlined,
              label: 'Total jam aktual',
              value: fmtDurasi(aktual),
              color: const Color(0xFF0E7490),
            ),
            StatTile(
              icon: Icons.more_time,
              label: 'Total lembur',
              value: fmtDurasi(lembur),
              color: const Color(0xFF0E7490),
            ),
          ],
        ),
        if (belumWajah > 0) ...[
          const SizedBox(height: 12),
          Text(
            '$belumWajah pegawai belum mendaftarkan wajah. Mereka perlu membuka menu Absensi di aplikasi.',
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
        const SizedBox(height: 16),
        if (rows.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.groups_outlined,
              title: 'Belum ada pegawai aktif',
              message: 'Pegawai aktif (bukan admin) pada outlet ini akan tampil di rekap.',
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                showCheckboxColumn: false,
                columnSpacing: 20,
                horizontalMargin: 16,
                headingRowColor: WidgetStateProperty.all(AppColors.background),
                headingTextStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
                columns: const [
                  DataColumn(label: Text('Pegawai')),
                  DataColumn(label: Text('Wajah')),
                  DataColumn(label: Text('Hadir'), numeric: true),
                  DataColumn(label: Text('Tidak hadir'), numeric: true),
                  DataColumn(label: Text('Terlambat'), numeric: true),
                  DataColumn(label: Text('Cuti'), numeric: true),
                  DataColumn(label: Text('Terjadwal'), numeric: true),
                  DataColumn(label: Text('Aktual'), numeric: true),
                  DataColumn(label: Text('Lembur'), numeric: true),
                ],
                rows: [
                  for (final r in rows)
                    DataRow(
                      onSelectChanged: (_) => _openDetail(r.profile),
                      cells: [
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 140, maxWidth: 220),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.profile.displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                if (r.profile.jabatan != null && r.profile.jabatan!.isNotEmpty)
                                  Text(
                                    r.profile.jabatan!,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          r.wajah
                              ? const Pill(
                                  label: 'Terdaftar',
                                  background: Color(0xFFDCFCE7),
                                  foreground: Color(0xFF166534),
                                  icon: Icons.check,
                                  dense: true,
                                )
                              : const Pill(
                                  label: 'Belum',
                                  background: Color(0xFFF1F5F9),
                                  foreground: AppColors.muted,
                                  dense: true,
                                ),
                        ),
                        DataCell(Text('${r.rekap.hadir}')),
                        DataCell(_count(r.rekap.tidakHadir, const Color(0xFFB91C1C))),
                        DataCell(_count(r.rekap.terlambat, const Color(0xFF9A3412))),
                        DataCell(Text('${r.rekap.cuti}')),
                        DataCell(Text(fmtDurasi(r.rekap.terjadwal))),
                        DataCell(Text(fmtDurasi(r.rekap.aktual))),
                        DataCell(Text(fmtDurasi(r.rekap.lembur))),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _count(int n, Color color) => Text(
        '$n',
        style: n > 0 ? TextStyle(color: color, fontWeight: FontWeight.w700) : null,
      );
}
