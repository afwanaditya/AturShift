import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

class _DasborData {
  const _DasborData({
    required this.pegawai,
    required this.types,
    required this.todaySchedules,
    required this.pending,
    required this.hadir,
  });

  final Map<String, Profile> pegawai;
  final Map<String, ShiftType> types;
  final List<Schedule> todaySchedules;
  final int pending;

  /// Jumlah pegawai yang sudah absen masuk hari ini.
  final int hadir;
}

/// Dasbor admin: ringkasan hari ini.
class DasborPage extends StatefulWidget {
  const DasborPage({super.key, required this.profile, required this.onNavigate});

  final Profile profile;
  final ValueChanged<int> onNavigate;

  @override
  State<DasborPage> createState() => _DasborPageState();
}

class _DasborPageState extends State<DasborPage> {
  late Future<_DasborData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DasborData> _load() async {
    final t = today();
    final res = await Future.wait<Object>([
      Repo.profiles(),
      Repo.shiftTypes(),
      Repo.schedules(t, t),
      Repo.pendingCount(),
      Repo.attendances(t, t),
    ]);
    return _DasborData(
      pegawai: byId(res[0] as List<Profile>, (p) => p.id),
      types: byId(res[1] as List<ShiftType>, (t) => t.id),
      todaySchedules: res[2] as List<Schedule>,
      pending: res[3] as int,
      hadir: (res[4] as List<Attendance>).where((a) => a.jamMasuk != null).length,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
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
            title: 'Dasbor',
            subtitle: '${fmtTanggalLengkap(today())} · Halo, ${widget.profile.firstName}',
            actions: [
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FutureView<_DasborData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_DasborData d) {
    final aktif = d.pegawai.values.where((p) => p.aktif && !p.isAdmin).length;
    final bekerja = d.todaySchedules.where((s) => s.isKerja).toList()
      ..sort((a, b) {
        final ja = d.types[a.shiftTypeId]?.jamMulai ?? '99';
        final jb = d.types[b.shiftTypeId]?.jamMulai ?? '99';
        final c = ja.compareTo(jb);
        if (c != 0) return c;
        return (d.pegawai[a.pegawaiId]?.displayName ?? '')
            .compareTo(d.pegawai[b.pegawaiId]?.displayName ?? '');
      });
    final cuti = d.todaySchedules.where((s) => s.isCuti).toList();
    final libur = d.todaySchedules.where((s) => s.isLibur).toList();

    final stats = [
      _Stat(Icons.people_outline, '$aktif', 'Pegawai aktif', AppColors.primary),
      _Stat(Icons.hourglass_top_outlined, '${d.pending}', 'Pengajuan menunggu', AppColors.accent),
      _Stat(Icons.work_outline, '${bekerja.length}', 'Bekerja hari ini', const Color(0xFF0E7490)),
      _Stat(Icons.how_to_reg_outlined, '${d.hadir}', 'Hadir hari ini', const Color(0xFF166534)),
      _Stat(Icons.beach_access_outlined, '${cuti.length}', 'Cuti hari ini', const Color(0xFFBE185D)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 1100
                ? 5
                : c.maxWidth >= 700
                    ? 3
                    : 2;
            const gap = 12.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final s in stats) SizedBox(width: w, child: _StatCard(s))],
            );
          },
        ),
        const SizedBox(height: 16),
        AppCard(
          color: d.pending > 0 ? const Color(0xFFFFF1EC) : Colors.white,
          borderColor: d.pending > 0 ? const Color(0xFFFED7CC) : AppColors.border,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  d.pending > 0
                      ? 'Ada ${d.pending} pengajuan yang menunggu keputusanmu.'
                      : 'Tidak ada pengajuan yang menunggu.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => widget.onNavigate(3),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Tinjau pengajuan'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SectionTitle(
          'Jadwal hari ini',
          trailing: TextButton(
            onPressed: () => widget.onNavigate(2),
            child: const Text('Buka jadwal shift'),
          ),
        ),
        if (d.todaySchedules.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'Belum ada jadwal hari ini',
              message: 'Susun jadwal di menu Jadwal Shift.',
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final s in [...bekerja, ...cuti, ...libur]) ...[
                  ListTile(
                    leading: d.pegawai[s.pegawaiId] == null
                        ? const CircleAvatar(child: Icon(Icons.person_outline))
                        : PersonAvatar(d.pegawai[s.pegawaiId]!),
                    title: Text(d.pegawai[s.pegawaiId]?.displayName ?? 'Pegawai'),
                    subtitle: Text(scheduleTimeLabel(s, d.types)),
                    trailing: ShiftChip.fromSchedule(s, d.types),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Stat {
  const _Stat(this.icon, this.value, this.label, this.color);

  final IconData icon;
  final String value;
  final String label;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.s);

  final _Stat s;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: s.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(s.icon, color: s.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(height: 1.1),
                ),
                Text(
                  s.label,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
