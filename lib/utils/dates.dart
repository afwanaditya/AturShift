/// Utilitas tanggal berbahasa Indonesia tanpa paket tambahan.
library;

const hariPanjang = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const hariPendek = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

const bulanPanjang = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const bulanPendek = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Tanggal tanpa jam (tengah malam waktu lokal).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime today() => dateOnly(DateTime.now());

/// Tambah/kurangi hari dengan aman (tanpa masalah jam).
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Format untuk kolom `date` di database: yyyy-mm-dd.
String dbDate(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Membaca `yyyy-mm-dd` dari database sebagai tanggal lokal.
DateTime parseDbDate(String s) {
  final p = s.split('-');
  return DateTime(
    int.parse(p[0]),
    int.parse(p[1]),
    int.parse(p[2].substring(0, 2)),
  );
}

/// Senin pada minggu yang memuat [d].
DateTime startOfWeek(DateTime d) => addDays(dateOnly(d), -(d.weekday - 1));

/// Selisih hari kalender dari [a] ke [b] (b - a).
int daysBetween(DateTime a, DateTime b) {
  final ua = DateTime.utc(a.year, a.month, a.day);
  final ub = DateTime.utc(b.year, b.month, b.day);
  return ub.difference(ua).inDays;
}

/// Senin
String fmtHari(DateTime d) => hariPanjang[d.weekday - 1];

/// Sen
String fmtHariPendek(DateTime d) => hariPendek[d.weekday - 1];

/// 13 Desember 2026
String fmtTanggal(DateTime d) => '${d.day} ${bulanPanjang[d.month - 1]} ${d.year}';

/// 13 Des
String fmtTanggalPendek(DateTime d) => '${d.day} ${bulanPendek[d.month - 1]}';

/// Minggu, 13 Desember 2026
String fmtTanggalLengkap(DateTime d) => '${fmtHari(d)}, ${fmtTanggal(d)}';

/// 13 Des 2026, 14.05
String fmtWaktu(DateTime d) {
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '${fmtTanggalPendek(d)} ${d.year}, $h.$m';
}

/// Rentang tanggal ringkas:
/// - 13 Des 2026
/// - 13–15 Des 2026
/// - 28 Nov – 3 Des 2026
/// - 30 Des 2026 – 2 Jan 2027
String fmtRange(DateTime a, DateTime b) {
  if (isSameDay(a, b)) return '${fmtTanggalPendek(a)} ${a.year}';
  if (a.year == b.year && a.month == b.month) {
    return '${a.day}–${b.day} ${bulanPendek[a.month - 1]} ${a.year}';
  }
  if (a.year == b.year) {
    return '${fmtTanggalPendek(a)} – ${fmtTanggalPendek(b)} ${a.year}';
  }
  return '${fmtTanggalPendek(a)} ${a.year} – ${fmtTanggalPendek(b)} ${b.year}';
}

/// `07:00:00` → `07.00`
String fmtTime(String hhmmss) {
  final p = hhmmss.split(':');
  if (p.length < 2) return hhmmss;
  return '${p[0].padLeft(2, '0')}.${p[1].padLeft(2, '0')}';
}

/// 07.05 (jam lokal)
String fmtJam(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}.${l.minute.toString().padLeft(2, '0')}';
}

/// Desember 2026
String fmtBulan(DateTime d) => '${bulanPanjang[d.month - 1]} ${d.year}';

/// Tanggal 1 pada bulan yang memuat [d].
DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);

/// Tanggal terakhir pada bulan yang memuat [d].
DateTime endOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 0);

/// Geser bulan sebanyak [n] (hasil: tanggal 1).
DateTime addMonths(DateTime d, int n) => DateTime(d.year, d.month + n, 1);
