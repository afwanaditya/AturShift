import '../models.dart';
import 'dates.dart';

/// Toleransi keterlambatan dari jam mulai shift.
const toleransiTerlambat = Duration(minutes: 15);

/// Durasi shift dari jam mulai–selesai. Shift yang lewat tengah malam
/// (mis. 23:00–07:00) dihitung 8 jam.
Duration shiftDuration(ShiftType t) {
  final mulai = _minutes(t.jamMulai);
  final selesai = _minutes(t.jamSelesai);
  var diff = selesai - mulai;
  if (diff <= 0) diff += 24 * 60;
  return Duration(minutes: diff);
}

/// Waktu mulai shift [t] pada tanggal [tanggal] (waktu lokal).
DateTime shiftStart(DateTime tanggal, ShiftType t) {
  final m = _minutes(t.jamMulai);
  return DateTime(tanggal.year, tanggal.month, tanggal.day, m ~/ 60, m % 60);
}

int _minutes(String hhmmss) {
  final p = hhmmss.split(':');
  final h = int.tryParse(p[0]) ?? 0;
  final m = p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0;
  return h * 60 + m;
}

/// 8j 30m · 45m · 0j
String fmtDurasi(Duration d) {
  final totalMin = d.inMinutes;
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h == 0 && m == 0) return '0j';
  if (h == 0) return '${m}m';
  if (m == 0) return '${h}j';
  return '${h}j ${m}m';
}

/// Satu hari dalam rekap.
class RekapHarian {
  const RekapHarian({
    required this.tanggal,
    required this.schedule,
    required this.attendance,
    required this.terjadwal,
    required this.aktual,
    required this.lembur,
    required this.terlambat,
    required this.tidakHadir,
  });

  final DateTime tanggal;
  final Schedule? schedule;
  final Attendance? attendance;

  /// Durasi shift terjadwal (0 bila tidak berstatus kerja).
  final Duration terjadwal;

  /// Durasi kerja aktual (0 bila belum absen keluar).
  final Duration aktual;
  final Duration lembur;
  final bool terlambat;

  /// Jadwal kerja yang tanggalnya sudah lewat tanpa absensi.
  final bool tidakHadir;

  bool get cuti => schedule?.isCuti ?? false;
}

/// Rekap jam kerja satu pegawai pada satu periode.
class Rekap {
  const Rekap({
    required this.hari,
    required this.hadir,
    required this.cuti,
    required this.tidakHadir,
    required this.terlambat,
    required this.terjadwal,
    required this.aktual,
    required this.lembur,
  });

  /// Semua hari yang punya jadwal atau absensi, urut tanggal.
  final List<RekapHarian> hari;
  final int hadir;
  final int cuti;
  final int tidakHadir;
  final int terlambat;
  final Duration terjadwal;
  final Duration aktual;
  final Duration lembur;
}

/// Menghitung rekap satu pegawai. [schedules] dan [attendances] harus
/// sudah difilter untuk pegawai tersebut dan periode [from]–[to].
Rekap hitungRekap({
  required DateTime from,
  required DateTime to,
  required List<Schedule> schedules,
  required List<Attendance> attendances,
  required Map<String, ShiftType> types,
  DateTime? hariIni,
}) {
  final now = hariIni ?? today();
  final schedByDate = <String, Schedule>{};
  for (final s in schedules) {
    if (daysBetween(from, s.tanggal) < 0 || daysBetween(s.tanggal, to) < 0) continue;
    schedByDate[dbDate(s.tanggal)] = s;
  }
  final attByDate = <String, Attendance>{};
  for (final a in attendances) {
    if (daysBetween(from, a.tanggal) < 0 || daysBetween(a.tanggal, to) < 0) continue;
    attByDate[dbDate(a.tanggal)] = a;
  }

  final keys = {...schedByDate.keys, ...attByDate.keys}.toList()..sort();

  final hari = <RekapHarian>[];
  var hadir = 0, cuti = 0, tidakHadir = 0, terlambat = 0;
  var terjadwal = Duration.zero, aktual = Duration.zero, lembur = Duration.zero;

  for (final k in keys) {
    final s = schedByDate[k];
    final a = attByDate[k];
    final tanggal = parseDbDate(k);
    final type = (s != null && s.isKerja) ? types[s.shiftTypeId] : null;

    final dJadwal = type == null ? Duration.zero : shiftDuration(type);
    final dAktual = a?.durasi ?? Duration.zero;
    final dLembur = (a?.durasi != null && dAktual > dJadwal) ? dAktual - dJadwal : Duration.zero;

    var telat = false;
    final masuk = a?.jamMasuk;
    if (type != null && masuk != null) {
      telat = masuk.toLocal().isAfter(shiftStart(tanggal, type).add(toleransiTerlambat));
    }
    final absen = s != null && s.isKerja && a?.jamMasuk == null && daysBetween(tanggal, now) > 0;

    if (masuk != null) hadir++;
    if (s != null && s.isCuti) cuti++;
    if (absen) tidakHadir++;
    if (telat) terlambat++;
    terjadwal += dJadwal;
    aktual += dAktual;
    lembur += dLembur;

    hari.add(RekapHarian(
      tanggal: tanggal,
      schedule: s,
      attendance: a,
      terjadwal: dJadwal,
      aktual: dAktual,
      lembur: dLembur,
      terlambat: telat,
      tidakHadir: absen,
    ));
  }

  return Rekap(
    hari: hari,
    hadir: hadir,
    cuti: cuti,
    tidakHadir: tidakHadir,
    terlambat: terlambat,
    terjadwal: terjadwal,
    aktual: aktual,
    lembur: lembur,
  );
}
