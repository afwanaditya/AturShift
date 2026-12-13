import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../services/face_service.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../utils/rekap.dart';
import '../../widgets/common.dart';

/// Absensi keluar hanya berlaku untuk absen masuk kurang dari 20 jam lalu,
/// agar shift malam yang lewat tengah malam tetap bisa absen keluar.
const _batasAbsenKeluar = Duration(hours: 20);

class _StatusData {
  const _StatusData({
    required this.face,
    required this.todaySchedule,
    required this.todayAttendance,
    required this.open,
    required this.types,
  });

  final FaceProfile? face;
  final Schedule? todaySchedule;
  final Attendance? todayAttendance;

  /// Absensi terakhir yang belum absen keluar (masih dalam batas 20 jam).
  final Attendance? open;
  final Map<String, ShiftType> types;
}

class _RekapData {
  const _RekapData({required this.rekap, required this.types});

  final Rekap rekap;
  final Map<String, ShiftType> types;
}

/// Menu Absensi pegawai: daftar wajah, absen masuk/keluar, rekap bulanan.
class AbsensiPage extends StatefulWidget {
  const AbsensiPage({super.key, required this.profile});

  final Profile profile;

  @override
  State<AbsensiPage> createState() => _AbsensiPageState();
}

class _AbsensiPageState extends State<AbsensiPage> {
  late Future<_StatusData> _status;
  late Future<_RekapData> _rekap;
  DateTime _month = startOfMonth(today());
  String? _busy; // 'daftar' | 'masuk' | 'keluar'
  String? get _unsupported => FaceService.unsupportedReason();

  String get _id => widget.profile.id;

  @override
  void initState() {
    super.initState();
    _status = _loadStatus();
    _rekap = _loadRekap();
  }

  Future<_StatusData> _loadStatus() async {
    final t = today();
    final res = await Future.wait<Object?>([
      Repo.faceProfile(_id),
      Repo.schedules(t, t, pegawaiId: _id),
      Repo.attendances(t, t, pegawaiId: _id),
      Repo.lastAttendance(_id),
      Repo.shiftTypes(),
    ]);
    final schedules = res[1] as List<Schedule>;
    final todayAtt = res[2] as List<Attendance>;
    final last = res[3] as Attendance?;
    Attendance? open;
    if (last != null && last.jamKeluar == null && last.jamMasuk != null) {
      final umur = DateTime.now().difference(last.jamMasuk!);
      if (umur < _batasAbsenKeluar) open = last;
    }
    return _StatusData(
      face: res[0] as FaceProfile?,
      todaySchedule: schedules.isEmpty ? null : schedules.first,
      todayAttendance: todayAtt.isEmpty ? null : todayAtt.first,
      open: open,
      types: byId(res[4] as List<ShiftType>, (t) => t.id),
    );
  }

  Future<_RekapData> _loadRekap() async {
    final from = _month;
    final to = endOfMonth(_month);
    final res = await Future.wait<Object>([
      Repo.schedules(from, to, pegawaiId: _id),
      Repo.attendances(from, to, pegawaiId: _id),
      Repo.shiftTypes(),
    ]);
    final types = byId(res[2] as List<ShiftType>, (t) => t.id);
    return _RekapData(
      types: types,
      rekap: hitungRekap(
        from: from,
        to: to,
        schedules: res[0] as List<Schedule>,
        attendances: res[1] as List<Attendance>,
        types: types,
      ),
    );
  }

  Future<void> _refresh() {
    setState(() {
      _status = _loadStatus();
      _rekap = _loadRekap();
    });
    return Future.wait([_status, _rekap]).then((_) {}, onError: (_) {});
  }

  void _changeMonth(DateTime m) {
    setState(() {
      _month = m;
      _rekap = _loadRekap();
    });
  }

  /// Buka kamera. Null bila dibatalkan atau gagal (pesan sudah ditampilkan).
  Future<FaceCapture?> _capture(String title, String instruction) async {
    try {
      return await FaceService.capture(title: title, instruction: instruction);
    } on FaceException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      return null;
    }
  }

  Future<void> _run(String action, Future<void> Function() body) async {
    if (_busy != null) return;
    setState(() => _busy = action);
    try {
      await body();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _daftar({bool ulang = false}) async {
    if (ulang) {
      final ok = await confirmDialog(
        context,
        title: 'Daftarkan ulang wajah?',
        message: 'Data wajah lama akan diganti dengan yang baru. '
            'Absensi berikutnya dicocokkan dengan wajah baru ini.',
        confirmLabel: 'Daftarkan ulang',
      );
      if (!ok || !mounted) return;
    }
    await _run('daftar', () async {
      final cap = await _capture(
        ulang ? 'Daftarkan ulang wajah' : 'Daftarkan wajah',
        'Lepas masker atau kacamata gelap, pastikan wajah terang dan berada di dalam bingkai.',
      );
      if (cap == null) return;
      final path = await Repo.uploadPhoto(Repo.photoPath('wajah'), cap.jpegBytes);
      await Repo.saveFaceProfile(
        pegawaiId: _id,
        descriptor: cap.descriptor,
        fotoPath: path,
      );
      if (!mounted) return;
      showSnack(context, 'Wajah berhasil didaftarkan. Kamu sudah bisa absen.');
      await _refresh();
    });
  }

  Future<void> _absenMasuk() async {
    await _run('masuk', () async {
      final s = await _loadStatus(); // data terbaru, jaga-jaga lewat tengah malam
      final face = s.face;
      if (face == null) throw Exception('Daftarkan wajah terlebih dahulu.');
      if (s.todayAttendance != null) throw Exception('Kamu sudah absen masuk hari ini.');

      final cap = await _capture(
        'Absen masuk',
        'Posisikan wajah di dalam bingkai, lalu tekan Ambil.',
      );
      if (cap == null) return;
      final jarak = faceDistance(cap.descriptor, face.descriptor);
      if (!isFaceMatch(jarak)) throw Exception('Wajah tidak cocok, coba lagi.');

      final tanggal = today();
      final path = await Repo.uploadPhoto(
        Repo.photoPath('masuk', tanggal: tanggal),
        cap.jpegBytes,
      );
      await Repo.clockIn(
        tanggal: tanggal,
        scheduleId: s.todaySchedule?.id,
        fotoPath: path,
        skor: jarak,
      );
      if (!mounted) return;
      showSnack(context, 'Absen masuk tercatat pukul ${fmtJam(DateTime.now())}.');
      await _refresh();
    });
  }

  Future<void> _absenKeluar() async {
    await _run('keluar', () async {
      final s = await _loadStatus();
      final face = s.face;
      final open = s.open;
      if (face == null) throw Exception('Daftarkan wajah terlebih dahulu.');
      if (open == null) {
        throw Exception('Tidak ada absen masuk yang bisa ditutup (maksimal 20 jam setelah masuk).');
      }

      final cap = await _capture(
        'Absen keluar',
        'Posisikan wajah di dalam bingkai, lalu tekan Ambil.',
      );
      if (cap == null) return;
      final jarak = faceDistance(cap.descriptor, face.descriptor);
      if (!isFaceMatch(jarak)) throw Exception('Wajah tidak cocok, coba lagi.');

      final path = await Repo.uploadPhoto(Repo.photoPath('keluar'), cap.jpegBytes);
      await Repo.clockOut(attendanceId: open.id, fotoPath: path, skor: jarak);
      if (!mounted) return;
      showSnack(context, 'Absen keluar tercatat pukul ${fmtJam(DateTime.now())}.');
      await _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: pagePadding(context),
        children: [
          Text('Absensi', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            fmtTanggalLengkap(today()),
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          if (_unsupported case final reason?) ...[
            _Notice(
              icon: Icons.videocam_off_outlined,
              text: '$reason Absensi wajah tidak bisa dipakai di sini.',
            ),
            const SizedBox(height: 12),
          ],
          FutureView<_StatusData>(
            future: _status,
            onRetry: _refresh,
            builder: (context, d) => _statusSection(d),
          ),
          const SizedBox(height: 24),
          const SectionTitle('Rekap jam kerja saya'),
          Align(
            alignment: Alignment.centerLeft,
            child: MonthNavigator(month: _month, onChanged: _changeMonth),
          ),
          const SizedBox(height: 12),
          FutureView<_RekapData>(
            future: _rekap,
            onRetry: () => setState(() => _rekap = _loadRekap()),
            builder: (context, d) => _rekapSection(d),
          ),
        ],
      ),
    );
  }

  Widget _statusSection(_StatusData d) {
    final canUse = _unsupported == null && _busy == null;
    final face = d.face;
    final att = d.todayAttendance;
    final open = d.open;
    final openFromEarlier = open != null && !isSameDay(open.tanggal, today());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (face == null) ...[
          _consentCard(canUse),
          const SizedBox(height: 12),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Status hari ini',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ),
                  ShiftChip.fromSchedule(d.todaySchedule, d.types),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                scheduleTimeLabel(d.todaySchedule, d.types),
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _TimeBox(
                      label: 'Masuk',
                      icon: Icons.login,
                      value: att?.jamMasuk == null ? '—' : fmtJam(att!.jamMasuk!),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TimeBox(
                      label: 'Keluar',
                      icon: Icons.logout,
                      value: att?.jamKeluar == null ? '—' : fmtJam(att!.jamKeluar!),
                    ),
                  ),
                ],
              ),
              if (openFromEarlier) ...[
                const SizedBox(height: 10),
                _Notice(
                  icon: Icons.nightlight_outlined,
                  text: 'Kamu absen masuk ${fmtHari(open.tanggal).toLowerCase()}, '
                      '${fmtTanggalPendek(open.tanggal)} pukul ${fmtJam(open.jamMasuk!)} '
                      'dan belum absen keluar.',
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: canUse && face != null && att == null ? _absenMasuk : null,
                      icon: _busy == 'masuk' ? const _Spinner() : const Icon(Icons.login),
                      label: const Text('Absen masuk'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: canUse && face != null && open != null ? _absenKeluar : null,
                      icon: _busy == 'keluar'
                          ? const _Spinner(color: AppColors.primary)
                          : const Icon(Icons.logout),
                      label: const Text('Absen keluar'),
                    ),
                  ),
                ],
              ),
              if (face != null && att != null && att.jamKeluar != null && open == null)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Absensi hari ini sudah lengkap.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
            ],
          ),
        ),
        if (face != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: canUse ? () => _daftar(ulang: true) : null,
              icon: _busy == 'daftar'
                  ? const _Spinner(color: AppColors.primary)
                  : const Icon(Icons.face_retouching_natural_outlined, size: 18),
              label: const Text('Daftarkan ulang wajah'),
            ),
          ),
      ],
    );
  }

  Widget _consentCard(bool canUse) {
    return AppCard(
      color: AppColors.soft,
      borderColor: AppColors.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.face_retouching_natural_outlined, color: AppColors.primary),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Daftarkan wajah',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Sebelum bisa absen, daftarkan wajahmu sekali. Dengan mendaftar, kamu setuju bahwa:',
          ),
          const SizedBox(height: 6),
          const _Bullet('Data wajah disimpan sebagai angka pengenal (bukan foto) '
              'dan hanya dipakai untuk mencocokkan wajah saat absensi.'),
          const _Bullet('Foto bukti saat mendaftar dan absen hanya bisa dilihat '
              'olehmu dan admin.'),
          const _Bullet('Admin dapat menghapus data wajahmu kapan saja, '
              'misalnya bila kamu ingin mendaftar ulang.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: canUse ? _daftar : null,
            icon: _busy == 'daftar' ? const _Spinner() : const Icon(Icons.camera_alt_outlined),
            label: const Text('Saya setuju, daftarkan wajah'),
          ),
        ],
      ),
    );
  }

  Widget _rekapSection(_RekapData d) {
    final r = d.rekap;
    final riwayat = r.hari.where((h) => h.attendance != null).toList().reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatGrid(
          children: [
            StatTile(
              icon: Icons.timer_outlined,
              label: 'Jam kerja aktual',
              value: fmtDurasi(r.aktual),
            ),
            StatTile(
              icon: Icons.schedule,
              label: 'Jam terjadwal',
              value: fmtDurasi(r.terjadwal),
            ),
            StatTile(
              icon: Icons.more_time,
              label: 'Lembur',
              value: fmtDurasi(r.lembur),
              color: const Color(0xFF0E7490),
            ),
            StatTile(
              icon: Icons.how_to_reg_outlined,
              label: 'Hari hadir',
              value: '${r.hadir}',
              color: const Color(0xFF166534),
            ),
            StatTile(
              icon: Icons.beach_access_outlined,
              label: 'Hari cuti',
              value: '${r.cuti}',
              color: const Color(0xFFBE185D),
            ),
            StatTile(
              icon: Icons.person_off_outlined,
              label: 'Tidak hadir',
              value: '${r.tidakHadir}',
              color: const Color(0xFFB91C1C),
            ),
            StatTile(
              icon: Icons.running_with_errors_outlined,
              label: 'Terlambat',
              value: '${r.terlambat}',
              color: AppColors.accent,
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionTitle('Riwayat absensi'),
        if (riwayat.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.event_note_outlined,
              title: 'Belum ada absensi di ${fmtBulan(_month)}',
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < riwayat.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                  _RiwayatRow(hari: riwayat[i], types: d.types),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _RiwayatRow extends StatelessWidget {
  const _RiwayatRow({required this.hari, required this.types});

  final RekapHarian hari;
  final Map<String, ShiftType> types;

  @override
  Widget build(BuildContext context) {
    final a = hari.attendance!;
    final masuk = a.jamMasuk == null ? '—' : fmtJam(a.jamMasuk!);
    final keluar = a.jamKeluar == null ? 'belum keluar' : fmtJam(a.jamKeluar!);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(
                  fmtHariPendek(hari.tanggal),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                Text(
                  '${hari.tanggal.day}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$masuk – $keluar', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      a.durasi == null ? 'Durasi —' : 'Durasi ${fmtDurasi(a.durasi!)}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    if (hari.lembur > Duration.zero)
                      Text(
                        '· lembur ${fmtDurasi(hari.lembur)}',
                        style: const TextStyle(color: Color(0xFF0E7490), fontSize: 13),
                      ),
                    if (hari.terlambat)
                      const Pill(
                        label: 'Terlambat',
                        background: Color(0xFFFFF1EC),
                        foreground: Color(0xFF9A3412),
                        dense: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ShiftChip.fromSchedule(hari.schedule, types, dense: true),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.icon, required this.value});

  final String label;
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: const Color(0xFF9A3412)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF9A3412)))),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 7, right: 8, left: 4),
            child: CircleAvatar(radius: 2.5, backgroundColor: AppColors.primary),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner({this.color = Colors.white});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}
