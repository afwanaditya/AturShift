import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';
import 'form_cuti_page.dart';
import 'form_shift_page.dart';

class _PengajuanData {
  const _PengajuanData({
    required this.leaves,
    required this.shifts,
    required this.invites,
    required this.profiles,
    required this.types,
  });

  final List<LeaveRequest> leaves;
  final List<ShiftChangeRequest> shifts;
  final List<ShiftChangeRequest> invites;
  final Map<String, Profile> profiles;
  final Map<String, ShiftType> types;

  String nama(String? id) => profiles[id]?.displayName ?? 'Pegawai';
}

/// Daftar pengajuan milik pegawai, ajakan tukar shift, dan tombol pengajuan baru.
class PengajuanPage extends StatefulWidget {
  const PengajuanPage({super.key, required this.profile});

  final Profile profile;

  @override
  State<PengajuanPage> createState() => _PengajuanPageState();
}

class _PengajuanPageState extends State<PengajuanPage> {
  late Future<_PengajuanData> _future;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PengajuanData> _load() async {
    final id = widget.profile.id;
    final res = await Future.wait<Object>([
      Repo.leaveRequests(pegawaiId: id),
      Repo.shiftRequests(pegawaiId: id),
      Repo.swapInvites(id),
      Repo.profiles(),
      Repo.shiftTypes(),
    ]);
    return _PengajuanData(
      leaves: res[0] as List<LeaveRequest>,
      shifts: res[1] as List<ShiftChangeRequest>,
      invites: res[2] as List<ShiftChangeRequest>,
      profiles: byId(res[3] as List<Profile>, (p) => p.id),
      types: byId(res[4] as List<ShiftType>, (t) => t.id),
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

  Future<void> _run(String id, Future<void> Function() action, String success) async {
    setState(() => _busy.add(id));
    try {
      await action();
      if (!mounted) return;
      showSnack(context, success);
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _respond(ShiftChangeRequest r, bool setuju, String namaPengaju) async {
    if (!setuju) {
      final ok = await confirmDialog(
        context,
        title: 'Tolak ajakan tukar?',
        message: 'Ajakan dari $namaPengaju untuk ${fmtRange(r.tanggalMulai, r.tanggalSelesai)} akan ditolak.',
        confirmLabel: 'Tolak',
        destructive: true,
      );
      if (!ok) return;
    }
    await _run(
      r.id,
      () => Repo.respondSwap(r.id, setuju),
      setuju
          ? 'Kamu menyetujui ajakan tukar. Tinggal menunggu persetujuan admin.'
          : 'Ajakan tukar ditolak.',
    );
  }

  Future<void> _cancel({required String id, required bool isLeave}) async {
    final ok = await confirmDialog(
      context,
      title: 'Batalkan pengajuan?',
      message: 'Pengajuan yang dibatalkan tidak bisa diaktifkan kembali.',
      confirmLabel: 'Batalkan pengajuan',
      cancelLabel: 'Kembali',
      destructive: true,
    );
    if (!ok) return;
    await _run(
      id,
      () => isLeave
          ? Repo.setLeaveStatus(id, statusDibatalkan)
          : Repo.setShiftStatus(id, statusDibatalkan),
      'Pengajuan dibatalkan.',
    );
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
          Text('Pengajuan', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text(
            'Ajukan cuti, ubah shift, atau tukar shift dengan rekan.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ActionTile(
                  icon: Icons.edit_calendar_outlined,
                  label: 'Ubah shift',
                  onTap: () => _open(FormShiftPage(profile: p)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionTile(
                  icon: Icons.swap_horiz,
                  label: 'Tukar shift',
                  onTap: () => _open(FormShiftPage(profile: p, initialJenis: 'tukar')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionTile(
                  icon: Icons.beach_access_outlined,
                  label: 'Ajukan cuti',
                  onTap: () => _open(FormCutiPage(profile: p)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FutureView<_PengajuanData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, data) => _content(data),
          ),
        ],
      ),
    );
  }

  Widget _content(_PengajuanData d) {
    // Riwayat gabungan, terbaru di atas.
    final items = <_HistoryItem>[
      for (final r in d.leaves) _HistoryItem.leave(r),
      for (final r in d.shifts) _HistoryItem.shift(r),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.invites.isNotEmpty) ...[
          SectionTitle('Ajakan tukar shift untukmu (${d.invites.length})'),
          for (final r in d.invites) ...[
            _inviteCard(r, d),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
        ],
        const SectionTitle('Riwayat pengajuan'),
        if (items.isEmpty)
          const EmptyState(
            icon: Icons.inbox_outlined,
            title: 'Belum ada pengajuan',
            message: 'Pengajuan cuti dan shift yang kamu kirim akan tampil di sini.',
          )
        else
          for (final it in items) ...[
            _historyCard(it, d),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _inviteCard(ShiftChangeRequest r, _PengajuanData d) {
    final busy = _busy.contains(r.id);
    final nama = d.nama(r.pegawaiId);
    return AppCard(
      color: const Color(0xFFFFF7ED),
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (d.profiles[r.pegawaiId] != null) ...[
                PersonAvatar(d.profiles[r.pegawaiId]!, radius: 18),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  '$nama mengajakmu tukar shift',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${fmtRange(r.tanggalMulai, r.tanggalSelesai)} · ${r.jumlahHari} hari',
          ),
          if (r.alasan != null && r.alasan!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '"${r.alasan}"',
                style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic),
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            'Jika disetujui admin, jadwalmu dan jadwalnya pada tanggal tersebut akan ditukar.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: busy ? null : () => _respond(r, false, nama),
                child: const Text('Tolak'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: busy ? null : () => _respond(r, true, nama),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Setuju'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyCard(_HistoryItem it, _PengajuanData d) {
    final busy = _busy.contains(it.id);
    final String title;
    final IconData icon;
    final leave = it.leave;
    final shift = it.shift;
    if (leave != null) {
      title = leave.jenisLabel;
      icon = Icons.beach_access_outlined;
    } else if (shift!.isTukar) {
      title = 'Tukar shift dengan ${d.nama(shift.rekanId)}';
      icon = Icons.swap_horiz;
    } else {
      final baru = shift.shiftTypeIdBaru == null
          ? 'Libur'
          : (d.types[shift.shiftTypeIdBaru]?.nama ?? 'shift lain');
      title = 'Ubah shift ke $baru';
      icon = Icons.edit_calendar_outlined;
    }
    final alasan = leave?.alasan ?? shift?.alasan;
    final catatan = leave?.catatanAdmin ?? shift?.catatanAdmin;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      '${fmtRange(it.mulai, it.selesai)} · ${daysBetween(it.mulai, it.selesai) + 1} hari',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(it.status),
            ],
          ),
          if (alasan != null && alasan.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 32),
              child: Text(
                'Alasan: $alasan',
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          if (shift != null && shift.isTukar && shift.isMenunggu)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 32),
              child: _RekanStatus(shift.rekanSetuju, shift.rekanStatusLabel),
            ),
          if (catatan != null && catatan.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 10, left: 32),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.chat_bubble_outline, size: 16, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Catatan admin: $catatan')),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 32),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Diajukan ${fmtWaktu(it.createdAt)}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ),
                if (it.status == statusMenunggu)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
                    onPressed: busy ? null : () => _cancel(id: it.id, isLeave: leave != null),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Batalkan'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryItem {
  _HistoryItem.leave(LeaveRequest r)
      : leave = r,
        shift = null,
        id = r.id,
        status = r.status,
        mulai = r.tanggalMulai,
        selesai = r.tanggalSelesai,
        createdAt = r.createdAt;

  _HistoryItem.shift(ShiftChangeRequest r)
      : leave = null,
        shift = r,
        id = r.id,
        status = r.status,
        mulai = r.tanggalMulai,
        selesai = r.tanggalSelesai,
        createdAt = r.createdAt;

  final LeaveRequest? leave;
  final ShiftChangeRequest? shift;
  final String id;
  final String status;
  final DateTime mulai;
  final DateTime selesai;
  final DateTime createdAt;
}

class _RekanStatus extends StatelessWidget {
  const _RekanStatus(this.setuju, this.label);

  final bool? setuju;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (setuju) {
      true => (const Color(0xFFDCFCE7), const Color(0xFF166534), Icons.check),
      false => (const Color(0xFFFEE2E2), const Color(0xFF991B1B), Icons.close),
      null => (const Color(0xFFF1F5F9), AppColors.muted, Icons.schedule),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Pill(label: label, background: bg, foreground: fg, icon: icon, dense: true),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
