import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

class _AdminPengajuanData {
  const _AdminPengajuanData({
    required this.leaves,
    required this.shifts,
    required this.profiles,
    required this.types,
  });

  final List<LeaveRequest> leaves;
  final List<ShiftChangeRequest> shifts;
  final Map<String, Profile> profiles;
  final Map<String, ShiftType> types;

  String nama(String? id) => profiles[id]?.displayName ?? 'Pegawai';
}

enum _Tab { shift, cuti }

/// Persetujuan pengajuan shift dan cuti oleh admin.
class PengajuanAdminPage extends StatefulWidget {
  const PengajuanAdminPage({super.key});

  @override
  State<PengajuanAdminPage> createState() => _PengajuanAdminPageState();
}

class _PengajuanAdminPageState extends State<PengajuanAdminPage> {
  _Tab _tab = _Tab.shift;
  bool _onlyPending = true;
  final Set<String> _busy = {};
  late Future<_AdminPengajuanData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AdminPengajuanData> _load() async {
    final res = await Future.wait<Object>([
      Repo.leaveRequests(),
      Repo.shiftRequests(),
      Repo.profiles(),
      Repo.shiftTypes(),
    ]);
    return _AdminPengajuanData(
      leaves: res[0] as List<LeaveRequest>,
      shifts: res[1] as List<ShiftChangeRequest>,
      profiles: byId(res[2] as List<Profile>, (p) => p.id),
      types: byId(res[3] as List<ShiftType>, (t) => t.id),
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  /// Dialog catatan opsional. Mengembalikan catatan ('' bila kosong),
  /// atau null bila dibatalkan.
  Future<String?> _askNote({
    required bool approve,
    required String summary,
    String? warning,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(approve: approve, summary: summary, warning: warning),
    );
  }

  Future<void> _process({
    required String id,
    required bool isLeave,
    required bool approve,
    required String summary,
    String? warning,
  }) async {
    final note = await _askNote(approve: approve, summary: summary, warning: warning);
    if (note == null || !mounted) return;
    setState(() => _busy.add(id));
    try {
      final status = approve ? statusDisetujui : statusDitolak;
      final catatan = note.isEmpty ? null : note;
      if (isLeave) {
        await Repo.setLeaveStatus(id, status, catatanAdmin: catatan);
      } else {
        await Repo.setShiftStatus(id, status, catatanAdmin: catatan);
      }
      if (!mounted) return;
      showSnack(
        context,
        approve ? 'Pengajuan disetujui. Jadwal sudah diperbarui.' : 'Pengajuan ditolak.',
      );
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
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
          PageHeader(
            title: 'Pengajuan',
            subtitle: 'Setujui atau tolak pengajuan ubah shift, tukar shift, dan cuti.',
            actions: [
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FutureView<_AdminPengajuanData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_AdminPengajuanData d) {
    final pendingShift = d.shifts.where((r) => r.isMenunggu).length;
    final pendingCuti = d.leaves.where((r) => r.isMenunggu).length;

    final cards = <Widget>[];
    if (_tab == _Tab.shift) {
      for (final r in d.shifts) {
        if (_onlyPending && !r.isMenunggu) continue;
        cards.add(_shiftCard(r, d));
      }
    } else {
      for (final r in d.leaves) {
        if (_onlyPending && !r.isMenunggu) continue;
        cards.add(_leaveCard(r, d));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<_Tab>(
              segments: [
                ButtonSegment(
                  value: _Tab.shift,
                  icon: const Icon(Icons.swap_horiz),
                  label: Text('Shift ($pendingShift)'),
                ),
                ButtonSegment(
                  value: _Tab.cuti,
                  icon: const Icon(Icons.beach_access_outlined),
                  label: Text('Cuti ($pendingCuti)'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            FilterChip(
              label: const Text('Hanya yang menunggu'),
              selected: _onlyPending,
              onSelected: (v) => setState(() => _onlyPending = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (cards.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.inbox_outlined,
              title: _onlyPending
                  ? 'Tidak ada pengajuan yang menunggu'
                  : 'Belum ada pengajuan',
              message: _tab == _Tab.shift
                  ? 'Pengajuan ubah dan tukar shift dari pegawai tampil di sini.'
                  : 'Pengajuan cuti dari pegawai tampil di sini.',
            ),
          )
        else
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 1000 ? 2 : 1;
              const gap = 12.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [for (final card in cards) SizedBox(width: w, child: card)],
              );
            },
          ),
      ],
    );
  }

  Widget _shiftCard(ShiftChangeRequest r, _AdminPengajuanData d) {
    final nama = d.nama(r.pegawaiId);
    final range = fmtRange(r.tanggalMulai, r.tanggalSelesai);
    final String jenis;
    final String detail;
    if (r.isTukar) {
      jenis = 'Tukar shift';
      detail = 'Dengan ${d.nama(r.rekanId)}';
    } else {
      jenis = 'Ubah shift';
      final baru = r.shiftTypeIdBaru == null ? null : d.types[r.shiftTypeIdBaru];
      detail = r.shiftTypeIdBaru == null
          ? 'Menjadi Libur'
          : 'Menjadi ${baru?.nama ?? 'shift lain'}${baru == null ? '' : ' (${baru.jamLabel})'}';
    }

    String? warning;
    if (r.isTukar && r.rekanSetuju != true) {
      warning = r.rekanSetuju == false
          ? '${d.nama(r.rekanId)} menolak ajakan tukar ini.'
          : '${d.nama(r.rekanId)} belum menyetujui ajakan tukar ini.';
    }

    return _RequestCard(
      profile: d.profiles[r.pegawaiId],
      nama: nama,
      jenis: jenis,
      icon: r.isTukar ? Icons.swap_horiz : Icons.edit_calendar_outlined,
      range: range,
      jumlahHari: r.jumlahHari,
      detail: detail,
      alasan: r.alasan,
      status: r.status,
      catatanAdmin: r.catatanAdmin,
      createdAt: r.createdAt,
      extra: r.isTukar
          ? _RekanPill(r.rekanSetuju, r.rekanStatusLabel)
          : null,
      busy: _busy.contains(r.id),
      onApprove: () => _process(
        id: r.id,
        isLeave: false,
        approve: true,
        summary: '$jenis $nama · $range. $detail.',
        warning: warning,
      ),
      onReject: () => _process(
        id: r.id,
        isLeave: false,
        approve: false,
        summary: '$jenis $nama · $range.',
      ),
    );
  }

  Widget _leaveCard(LeaveRequest r, _AdminPengajuanData d) {
    final nama = d.nama(r.pegawaiId);
    final range = fmtRange(r.tanggalMulai, r.tanggalSelesai);
    return _RequestCard(
      profile: d.profiles[r.pegawaiId],
      nama: nama,
      jenis: r.jenisLabel,
      icon: Icons.beach_access_outlined,
      range: range,
      jumlahHari: r.jumlahHari,
      detail: r.jenis == 'tahunan'
          ? 'Memotong saldo cuti tahunan bila disetujui'
          : 'Tidak memotong saldo cuti tahunan',
      alasan: r.alasan,
      status: r.status,
      catatanAdmin: r.catatanAdmin,
      createdAt: r.createdAt,
      busy: _busy.contains(r.id),
      onApprove: () => _process(
        id: r.id,
        isLeave: true,
        approve: true,
        summary: '${r.jenisLabel} $nama · $range (${r.jumlahHari} hari).',
      ),
      onReject: () => _process(
        id: r.id,
        isLeave: true,
        approve: false,
        summary: '${r.jenisLabel} $nama · $range (${r.jumlahHari} hari).',
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.profile,
    required this.nama,
    required this.jenis,
    required this.icon,
    required this.range,
    required this.jumlahHari,
    required this.detail,
    required this.alasan,
    required this.status,
    required this.catatanAdmin,
    required this.createdAt,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    this.extra,
  });

  final Profile? profile;
  final String nama;
  final String jenis;
  final IconData icon;
  final String range;
  final int jumlahHari;
  final String detail;
  final String? alasan;
  final String status;
  final String? catatanAdmin;
  final DateTime createdAt;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final pending = status == statusMenunggu;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (profile != null)
                PersonAvatar(profile!)
              else
                const CircleAvatar(child: Icon(Icons.person_outline)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Icon(icon, size: 16, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text(jenis, style: const TextStyle(color: AppColors.primary)),
                      ],
                    ),
                  ],
                ),
              ),
              StatusBadge(status),
            ],
          ),
          const SizedBox(height: 12),
          _line(Icons.date_range_outlined, '$range · $jumlahHari hari'),
          _line(Icons.info_outline, detail),
          if (alasan != null && alasan!.isNotEmpty)
            _line(Icons.notes_outlined, 'Alasan: $alasan'),
          if (extra != null)
            Padding(padding: const EdgeInsets.only(top: 4, left: 24), child: extra),
          if (catatanAdmin != null && catatanAdmin!.isNotEmpty)
            _line(Icons.chat_bubble_outline, 'Catatan admin: $catatanAdmin'),
          const SizedBox(height: 4),
          Text(
            'Diajukan ${fmtWaktu(createdAt)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          if (pending) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onReject,
                  icon: const Icon(Icons.close),
                  label: const Text('Tolak'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: busy ? null : onApprove,
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Setujui'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _RekanPill extends StatelessWidget {
  const _RekanPill(this.setuju, this.label);

  final bool? setuju;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (setuju) {
      true => (const Color(0xFFDCFCE7), const Color(0xFF166534), Icons.check),
      false => (const Color(0xFFFEE2E2), const Color(0xFF991B1B), Icons.close),
      null => (const Color(0xFFF1F5F9), AppColors.muted, Icons.schedule),
    };
    return Pill(label: label, background: bg, foreground: fg, icon: icon, dense: true);
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.approve, required this.summary, this.warning});

  final bool approve;
  final String summary;
  final String? warning;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approve = widget.approve;
    final summary = widget.summary;
    final warning = widget.warning;
    final ctx = context;
    return AlertDialog(
      title: Text(approve ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(summary),
            if (warning != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFF92400E), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(warning, style: const TextStyle(color: Color(0xFF92400E))),
                    ),
                  ],
                ),
              ),
            ],
            if (approve) ...[
              const SizedBox(height: 8),
              const Text(
                'Jadwal akan diperbarui otomatis setelah disetujui.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk pegawai (opsional)',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: approve
              ? null
              : FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(approve ? 'Setujui' : 'Tolak'),
        ),
      ],
    );
  }
}
