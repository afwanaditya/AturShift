import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../services/face_service.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../utils/rekap.dart';
import '../../widgets/common.dart';

class _DetailData {
  const _DetailData({
    required this.rekap,
    required this.types,
    required this.face,
    required this.urls,
  });

  final Rekap rekap;
  final Map<String, ShiftType> types;
  final FaceProfile? face;

  /// path foto → signed URL
  final Map<String, String> urls;

  String? url(String? path) => path == null ? null : urls[path];
}

/// Detail absensi satu pegawai: riwayat harian, foto, skor, reset wajah.
class AbsensiDetailPage extends StatefulWidget {
  const AbsensiDetailPage({super.key, required this.profile, required this.month});

  final Profile profile;
  final DateTime month;

  @override
  State<AbsensiDetailPage> createState() => _AbsensiDetailPageState();
}

class _AbsensiDetailPageState extends State<AbsensiDetailPage> {
  late DateTime _month = startOfMonth(widget.month);
  late Future<_DetailData> _future;
  bool _resetting = false;

  String get _id => widget.profile.id;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DetailData> _load() async {
    final from = _month;
    final to = endOfMonth(_month);
    final res = await Future.wait<Object?>([
      Repo.schedules(from, to, pegawaiId: _id),
      Repo.attendances(from, to, pegawaiId: _id),
      Repo.shiftTypes(),
      Repo.faceProfile(_id),
    ]);
    final attendances = res[1] as List<Attendance>;
    final face = res[3] as FaceProfile?;
    final types = byId(res[2] as List<ShiftType>, (t) => t.id);

    final paths = <String>[
      for (final a in attendances) ...[
        if (a.fotoMasukPath != null) a.fotoMasukPath!,
        if (a.fotoKeluarPath != null) a.fotoKeluarPath!,
      ],
      if (face?.fotoPath != null) face!.fotoPath!,
    ];
    final urls = await Repo.signedPhotoUrls(paths);

    return _DetailData(
      types: types,
      face: face,
      urls: urls,
      rekap: hitungRekap(
        from: from,
        to: to,
        schedules: res[0] as List<Schedule>,
        attendances: attendances,
        types: types,
      ),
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

  Future<void> _resetFace() async {
    final ok = await confirmDialog(
      context,
      title: 'Reset data wajah?',
      message: 'Data wajah ${widget.profile.displayName} akan dihapus. '
          'Pegawai harus mendaftarkan wajah lagi sebelum bisa absen. '
          'Riwayat absensi tidak ikut terhapus.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _resetting = true);
    try {
      await Repo.deleteFaceProfile(_id);
      if (!mounted) return;
      showSnack(context, 'Data wajah ${widget.profile.displayName} dihapus.');
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Scaffold(
      appBar: AppBar(title: Text('Absensi ${p.displayName}')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: pagePadding(context, maxWidth: 900),
          children: [
            Row(
              children: [
                PersonAvatar(p, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.displayName, style: Theme.of(context).textTheme.titleLarge),
                      Text(
                        [if (p.jabatan != null && p.jabatan!.isNotEmpty) p.jabatan!, p.email]
                            .join(' · '),
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: MonthNavigator(month: _month, onChanged: _changeMonth),
            ),
            const SizedBox(height: 16),
            FutureView<_DetailData>(
              future: _future,
              onRetry: _refresh,
              builder: (context, d) => _content(d),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(_DetailData d) {
    final r = d.rekap;
    final hari = r.hari.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _faceCard(d),
        const SizedBox(height: 16),
        StatGrid(
          minTileWidth: 140,
          children: [
            StatTile(label: 'Hadir', value: '${r.hadir}'),
            StatTile(label: 'Tidak hadir', value: '${r.tidakHadir}'),
            StatTile(label: 'Terlambat', value: '${r.terlambat}'),
            StatTile(label: 'Cuti', value: '${r.cuti}'),
            StatTile(label: 'Jam terjadwal', value: fmtDurasi(r.terjadwal)),
            StatTile(label: 'Jam aktual', value: fmtDurasi(r.aktual)),
            StatTile(label: 'Lembur', value: fmtDurasi(r.lembur)),
          ],
        ),
        const SizedBox(height: 20),
        const SectionTitle('Riwayat harian'),
        if (hari.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.event_note_outlined,
              title: 'Tidak ada jadwal maupun absensi di ${fmtBulan(_month)}',
            ),
          )
        else
          for (final h in hari) ...[
            _dayCard(h, d),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _faceCard(_DetailData d) {
    final face = d.face;
    return AppCard(
      child: Row(
        children: [
          if (face != null)
            PhotoThumb(url: d.url(face.fotoPath), size: 52, caption: 'Foto pendaftaran wajah')
          else
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.face_outlined, color: AppColors.muted),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  face == null ? 'Wajah belum terdaftar' : 'Wajah terdaftar',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  face == null
                      ? 'Pegawai perlu mendaftarkan wajah di menu Absensi.'
                      : face.updatedAt == null
                          ? 'Dipakai untuk mencocokkan wajah saat absensi.'
                          : 'Diperbarui ${fmtWaktu(face.updatedAt!)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          if (face != null)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
              onPressed: _resetting ? null : _resetFace,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset data wajah'),
            ),
        ],
      ),
    );
  }

  Widget _dayCard(RekapHarian h, _DetailData d) {
    final a = h.attendance;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  fmtTanggalLengkap(h.tanggal),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              ShiftChip.fromSchedule(h.schedule, d.types, dense: true),
            ],
          ),
          Text(
            scheduleTimeLabel(h.schedule, d.types),
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          if (a == null)
            Text(
              h.tidakHadir
                  ? 'Tidak hadir (tidak ada absensi)'
                  : h.cuti
                      ? 'Cuti'
                      : 'Belum ada absensi',
              style: TextStyle(
                color: h.tidakHadir ? const Color(0xFFB91C1C) : AppColors.muted,
                fontWeight: h.tidakHadir ? FontWeight.w600 : FontWeight.w400,
              ),
            )
          else ...[
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                _PunchInfo(
                  label: 'Masuk',
                  time: a.jamMasuk,
                  skor: a.skorMasuk,
                  url: d.url(a.fotoMasukPath),
                  tanggal: h.tanggal,
                ),
                _PunchInfo(
                  label: 'Keluar',
                  time: a.jamKeluar,
                  skor: a.skorKeluar,
                  url: d.url(a.fotoKeluarPath),
                  tanggal: h.tanggal,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  a.durasi == null ? 'Durasi —' : 'Durasi ${fmtDurasi(a.durasi!)}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                if (h.lembur > Duration.zero)
                  Pill(
                    label: 'Lembur ${fmtDurasi(h.lembur)}',
                    background: const Color(0xFFE0F2FE),
                    foreground: const Color(0xFF075985),
                    dense: true,
                  ),
                if (h.terlambat)
                  const Pill(
                    label: 'Terlambat',
                    background: Color(0xFFFFF1EC),
                    foreground: Color(0xFF9A3412),
                    dense: true,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PunchInfo extends StatelessWidget {
  const _PunchInfo({
    required this.label,
    required this.time,
    required this.skor,
    required this.url,
    required this.tanggal,
  });

  final String label;
  final DateTime? time;
  final double? skor;
  final String? url;
  final DateTime tanggal;

  @override
  Widget build(BuildContext context) {
    final t = time;
    final s = skor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhotoThumb(
          url: t == null ? null : url,
          caption: t == null
              ? label
              : '$label · ${fmtTanggalPendek(tanggal)} ${fmtJam(t)}',
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            Text(
              t == null ? '—' : _jamLabel(t),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            if (s != null)
              Text(
                'Jarak wajah ${s.toStringAsFixed(2)} '
                '${isFaceMatch(s) ? '(cocok)' : '(tidak cocok)'}',
                style: TextStyle(
                  fontSize: 12,
                  color: isFaceMatch(s) ? const Color(0xFF166534) : const Color(0xFFB91C1C),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Tambah tanggal bila jamnya jatuh di hari lain (shift malam).
  String _jamLabel(DateTime t) {
    final local = t.toLocal();
    if (isSameDay(local, tanggal)) return fmtJam(local);
    return '${fmtJam(local)} (${fmtTanggalPendek(local)})';
  }
}
