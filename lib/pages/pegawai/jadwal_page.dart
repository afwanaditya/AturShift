import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import 'form_shift_page.dart';

class _JadwalData {
  const _JadwalData({
    required this.profiles,
    required this.types,
    required this.schedules,
  });

  final List<Profile> profiles;
  final Map<String, ShiftType> types;

  /// key: `pegawai_id|yyyy-mm-dd`
  final Map<String, Schedule> schedules;

  Schedule? of(String pegawaiId, DateTime d) => schedules['$pegawaiId|${dbDate(d)}'];
}

enum _Mode { saya, tim }

/// Jadwal saya dan roster tim per minggu.
class JadwalPage extends StatefulWidget {
  const JadwalPage({super.key, required this.profile});

  final Profile profile;

  @override
  State<JadwalPage> createState() => _JadwalPageState();
}

class _JadwalPageState extends State<JadwalPage> {
  _Mode _mode = _Mode.saya;
  DateTime _weekStart = startOfWeek(today());
  int _dayIndex = today().weekday - 1;
  late Future<_JadwalData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_JadwalData> _load() async {
    final from = _weekStart;
    final res = await Future.wait<Object>([
      Repo.profiles(),
      Repo.shiftTypes(),
      Repo.schedules(from, addDays(from, 6)),
    ]);
    return _JadwalData(
      profiles: res[0] as List<Profile>,
      types: byId(res[1] as List<ShiftType>, (t) => t.id),
      schedules: {
        for (final s in res[2] as List<Schedule>) '${s.pegawaiId}|${dbDate(s.tanggal)}': s,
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
      final t = today();
      final diff = daysBetween(start, t);
      _dayIndex = (diff >= 0 && diff < 7) ? diff : 0;
      _future = _load();
    });
  }

  Future<void> _ajakTukar(Profile rekan, DateTime date) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormShiftPage(
          profile: widget.profile,
          initialJenis: 'tukar',
          initialRekanId: rekan.id,
          initialDate: date,
        ),
      ),
    );
    if (changed == true && mounted) {
      showSnack(context, 'Ajakan tukar terkirim. Lihat statusnya di menu Pengajuan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding(context),
        children: [
          SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(
                value: _Mode.saya,
                icon: Icon(Icons.person_outline),
                label: Text('Jadwal saya'),
              ),
              ButtonSegment(
                value: _Mode.tim,
                icon: Icon(Icons.groups_outlined),
                label: Text('Roster tim'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 12),
          WeekNavigator(weekStart: _weekStart, onChanged: _changeWeek),
          const SizedBox(height: 16),
          FutureView<_JadwalData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, data) =>
                _mode == _Mode.saya ? _mySchedule(data) : _roster(data),
          ),
        ],
      ),
    );
  }

  Widget _mySchedule(_JadwalData d) {
    final t = today();
    return Column(
      children: [
        for (var i = 0; i < 7; i++) ...[
          Builder(builder: (context) {
            final date = addDays(_weekStart, i);
            final s = d.of(widget.profile.id, date);
            final isToday = isSameDay(date, t);
            return AppCard(
              borderColor: isToday ? AppColors.primary : AppColors.border,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Column(
                      children: [
                        Text(
                          fmtHariPendek(date),
                          style: TextStyle(
                            color: isToday ? AppColors.primary : AppColors.muted,
                            fontSize: 12,
                            fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: isToday ? AppColors.primary : AppColors.dark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isToday ? '${fmtHari(date)} (hari ini)' : fmtHari(date),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          scheduleTimeLabel(s, d.types),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  ShiftChip.fromSchedule(s, d.types),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _roster(_JadwalData d) {
    final me = widget.profile;
    final date = addDays(_weekStart, _dayIndex);
    final canSwap = daysBetween(today(), date) >= 0;

    // Rekan satu outlet; semua pegawai jika outlet saya belum diatur.
    final team = d.profiles.where((p) {
      if (!p.aktif || p.isAdmin) return p.id == me.id;
      if (me.outletId == null) return true;
      return p.outletId == me.outletId;
    }).toList()
      ..sort((a, b) {
        if (a.id == me.id) return -1;
        if (b.id == me.id) return 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      '${fmtHariPendek(addDays(_weekStart, i))} ${addDays(_weekStart, i).day}',
                    ),
                    selected: _dayIndex == i,
                    onSelected: (_) => setState(() => _dayIndex = i),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          me.outletId == null
              ? '${fmtTanggalLengkap(date)} · semua pegawai'
              : '${fmtTanggalLengkap(date)} · rekan satu outlet',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        if (team.length <= 1)
          const EmptyState(
            icon: Icons.groups_outlined,
            title: 'Belum ada rekan satu tim',
            message: 'Rekan akan muncul setelah admin mengatur outlet pegawai.',
          )
        else
          for (final p in team) ...[
            AppCard(
              borderColor: p.id == me.id ? AppColors.primary : AppColors.border,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  PersonAvatar(p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.id == me.id ? '${p.displayName} (kamu)' : p.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          scheduleTimeLabel(d.of(p.id, date), d.types),
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ShiftChip.fromSchedule(d.of(p.id, date), d.types, dense: true),
                      if (p.id != me.id && canSwap)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _ajakTukar(p, date),
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          label: const Text('Ajak tukar'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
