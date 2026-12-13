import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import 'form_cuti_page.dart';
import 'form_shift_page.dart';

class _BerandaData {
  const _BerandaData({
    required this.schedules,
    required this.types,
    required this.balance,
    required this.pending,
    required this.invites,
  });

  final Map<String, Schedule> schedules; // key: yyyy-mm-dd
  final Map<String, ShiftType> types;
  final LeaveBalance balance;
  final int pending;
  final int invites;
}

/// Beranda pegawai: shift hari ini, saldo cuti, dan 7 hari ke depan.
class BerandaPage extends StatefulWidget {
  const BerandaPage({
    super.key,
    required this.profile,
    required this.onNavigate,
    this.company,
  });

  final Profile profile;
  final Company? company;
  final ValueChanged<int> onNavigate;

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  late Future<_BerandaData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_BerandaData> _load() async {
    final id = widget.profile.id;
    final t = today();
    final res = await Future.wait<Object>([
      Repo.schedules(t, addDays(t, 7), pegawaiId: id),
      Repo.shiftTypes(),
      Repo.leaveBalance(id, t.year),
      Repo.pendingCount(pegawaiId: id),
      Repo.swapInvites(id),
    ]);
    final schedules = res[0] as List<Schedule>;
    return _BerandaData(
      schedules: {for (final s in schedules) dbDate(s.tanggal): s},
      types: byId(res[1] as List<ShiftType>, (t) => t.id),
      balance: res[2] as LeaveBalance,
      pending: res[3] as int,
      invites: (res[4] as List).length,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  Future<void> _open(Widget page) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => page),
    );
    if (changed == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding(context),
        children: [
          if (widget.company != null) ...[
            Row(
              children: [
                const Icon(Icons.business_outlined, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    widget.company!.nama,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Text(
            fmtTanggalLengkap(today()),
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            'Halo, ${p.firstName}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (p.jabatan != null && p.jabatan!.isNotEmpty)
            Text(p.jabatan!, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 20),
          FutureView<_BerandaData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, data) => _content(data),
          ),
        ],
      ),
    );
  }

  Widget _content(_BerandaData d) {
    final t = today();
    final todaySchedule = d.schedules[dbDate(t)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TodayCard(schedule: todaySchedule, types: d.types),
        const SizedBox(height: 12),
        if (d.invites > 0) ...[
          AppCard(
            color: const Color(0xFFFFF1EC),
            borderColor: const Color(0xFFFED7CC),
            onTap: () => widget.onNavigate(2),
            child: Row(
              children: [
                const Icon(Icons.swap_horiz, color: AppColors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Ada ${d.invites} ajakan tukar shift untukmu',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.beach_access_outlined,
                value: '${d.balance.sisa}',
                label: 'Sisa cuti ${d.balance.tahun}',
                hint: 'dari ${d.balance.jatah} hari',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.hourglass_top_outlined,
                value: '${d.pending}',
                label: 'Pengajuan menunggu',
                hint: 'Lihat pengajuan',
                onTap: () => widget.onNavigate(2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _open(FormShiftPage(profile: widget.profile)),
                icon: const Icon(Icons.edit_calendar_outlined),
                label: const Text('Ubah shift'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _open(FormCutiPage(profile: widget.profile)),
                icon: const Icon(Icons.beach_access_outlined),
                label: const Text('Ajukan cuti'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionTitle('7 hari ke depan'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 1; i <= 7; i++) ...[
                if (i > 1) const Divider(height: 1, indent: 16, endIndent: 16),
                _DayRow(
                  date: addDays(t, i),
                  schedule: d.schedules[dbDate(addDays(t, i))],
                  types: d.types,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.schedule, required this.types});

  final Schedule? schedule;
  final Map<String, ShiftType> types;

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    String title;
    String sub;
    IconData icon;
    if (s == null) {
      title = 'Belum ada jadwal';
      sub = 'Admin belum menyusun shift untuk hari ini';
      icon = Icons.event_busy_outlined;
    } else if (s.isCuti) {
      title = 'Cuti';
      sub = 'Selamat beristirahat';
      icon = Icons.beach_access_outlined;
    } else if (s.isLibur) {
      title = 'Libur';
      sub = 'Tidak ada shift hari ini';
      icon = Icons.weekend_outlined;
    } else {
      final type = types[s.shiftTypeId];
      title = type == null ? 'Kerja' : 'Shift ${type.nama}';
      sub = type?.jamLabel ?? 'Jam belum diatur';
      icon = Icons.work_outline;
    }
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Shift hari ini',
                  style: TextStyle(color: Color(0xFFC7D2FE)),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.hint,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(height: 1),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(hint, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.date, required this.schedule, required this.types});

  final DateTime date;
  final Schedule? schedule;
  final Map<String, ShiftType> types;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(
                  fmtHariPendek(date),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                Text(
                  '${date.day}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              scheduleTimeLabel(schedule, types),
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          ShiftChip.fromSchedule(schedule, types),
        ],
      ),
    );
  }
}
