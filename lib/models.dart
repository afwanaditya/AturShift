import 'utils/dates.dart';

/// Data profil pengguna dari tabel `profiles`.
class Profile {
  const Profile({
    required this.id,
    required this.email,
    required this.role,
    this.nama,
    this.fotoUrl,
    this.jabatan,
    this.outletId,
    this.noHp,
    this.aktif = true,
  });

  final String id;
  final String email;
  final String role;
  final String? nama;
  final String? fotoUrl;
  final String? jabatan;
  final String? outletId;
  final String? noHp;
  final bool aktif;

  bool get isAdmin => role == 'admin';

  String get displayName {
    final n = nama;
    if (n == null || n.trim().isEmpty) return email;
    return n;
  }

  String get firstName => displayName.split(' ').first;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    final buf = StringBuffer();
    for (final p in parts.take(2)) {
      if (p.isNotEmpty) buf.write(p[0].toUpperCase());
    }
    return buf.isEmpty ? '?' : buf.toString();
  }

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      email: (map['email'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'pegawai',
      nama: map['nama'] as String?,
      fotoUrl: map['foto_url'] as String?,
      jabatan: map['jabatan'] as String?,
      outletId: map['outlet_id'] as String?,
      noHp: map['no_hp'] as String?,
      aktif: (map['aktif'] as bool?) ?? true,
    );
  }
}

/// Outlet / lokasi kerja.
class Outlet {
  const Outlet({required this.id, required this.nama, this.alamat});

  final String id;
  final String nama;
  final String? alamat;

  factory Outlet.fromMap(Map<String, dynamic> map) {
    return Outlet(
      id: map['id'] as String,
      nama: (map['nama'] as String?) ?? '-',
      alamat: map['alamat'] as String?,
    );
  }
}

/// Jenis shift, misalnya Pagi 07.00–15.00.
class ShiftType {
  const ShiftType({
    required this.id,
    required this.nama,
    required this.jamMulai,
    required this.jamSelesai,
    this.warna,
  });

  final String id;
  final String nama;

  /// Format dari database: `HH:mm:ss`.
  final String jamMulai;
  final String jamSelesai;
  final String? warna;

  String get jamLabel => '${fmtTime(jamMulai)}–${fmtTime(jamSelesai)}';

  factory ShiftType.fromMap(Map<String, dynamic> map) {
    return ShiftType(
      id: map['id'] as String,
      nama: (map['nama'] as String?) ?? '-',
      jamMulai: (map['jam_mulai'] as String?) ?? '00:00:00',
      jamSelesai: (map['jam_selesai'] as String?) ?? '00:00:00',
      warna: map['warna'] as String?,
    );
  }
}

/// Satu baris jadwal: satu pegawai pada satu tanggal.
class Schedule {
  const Schedule({
    required this.id,
    required this.pegawaiId,
    required this.tanggal,
    required this.status,
    this.shiftTypeId,
    this.catatan,
  });

  final String id;
  final String pegawaiId;
  final DateTime tanggal;
  final String? shiftTypeId;

  /// 'kerja' | 'libur' | 'cuti'
  final String status;
  final String? catatan;

  bool get isKerja => status == 'kerja';
  bool get isLibur => status == 'libur';
  bool get isCuti => status == 'cuti';

  factory Schedule.fromMap(Map<String, dynamic> map) {
    return Schedule(
      id: map['id'] as String,
      pegawaiId: map['pegawai_id'] as String,
      tanggal: parseDbDate(map['tanggal'] as String),
      shiftTypeId: map['shift_type_id'] as String?,
      status: (map['status'] as String?) ?? 'kerja',
      catatan: map['catatan'] as String?,
    );
  }
}

const statusMenunggu = 'menunggu';
const statusDisetujui = 'disetujui';
const statusDitolak = 'ditolak';
const statusDibatalkan = 'dibatalkan';

/// Pengajuan cuti.
class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.pegawaiId,
    required this.jenis,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    required this.status,
    required this.createdAt,
    this.alasan,
    this.catatanAdmin,
    this.diprosesPada,
  });

  final String id;
  final String pegawaiId;

  /// 'tahunan' | 'sakit' | 'izin'
  final String jenis;
  final DateTime tanggalMulai;
  final DateTime tanggalSelesai;
  final String status;
  final DateTime createdAt;
  final String? alasan;
  final String? catatanAdmin;
  final DateTime? diprosesPada;

  bool get isMenunggu => status == statusMenunggu;
  int get jumlahHari => daysBetween(tanggalMulai, tanggalSelesai) + 1;
  String get jenisLabel => leaveJenisLabel(jenis);

  factory LeaveRequest.fromMap(Map<String, dynamic> map) {
    return LeaveRequest(
      id: map['id'] as String,
      pegawaiId: map['pegawai_id'] as String,
      jenis: (map['jenis'] as String?) ?? 'tahunan',
      tanggalMulai: parseDbDate(map['tanggal_mulai'] as String),
      tanggalSelesai: parseDbDate(map['tanggal_selesai'] as String),
      status: (map['status'] as String?) ?? statusMenunggu,
      createdAt: _parseTs(map['created_at']) ?? DateTime.now(),
      alasan: map['alasan'] as String?,
      catatanAdmin: map['catatan_admin'] as String?,
      diprosesPada: _parseTs(map['diproses_pada']),
    );
  }
}

String leaveJenisLabel(String jenis) {
  switch (jenis) {
    case 'sakit':
      return 'Cuti sakit';
    case 'izin':
      return 'Izin';
    default:
      return 'Cuti tahunan';
  }
}

/// Pengajuan ubah shift atau tukar shift dengan rekan.
class ShiftChangeRequest {
  const ShiftChangeRequest({
    required this.id,
    required this.pegawaiId,
    required this.jenis,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    required this.status,
    required this.createdAt,
    this.shiftTypeIdBaru,
    this.rekanId,
    this.rekanSetuju,
    this.alasan,
    this.catatanAdmin,
    this.diprosesPada,
  });

  final String id;
  final String pegawaiId;

  /// 'ubah' | 'tukar'
  final String jenis;
  final DateTime tanggalMulai;
  final DateTime tanggalSelesai;
  final String status;
  final DateTime createdAt;

  /// Null berarti libur (khusus jenis 'ubah').
  final String? shiftTypeIdBaru;
  final String? rekanId;
  final bool? rekanSetuju;
  final String? alasan;
  final String? catatanAdmin;
  final DateTime? diprosesPada;

  bool get isTukar => jenis == 'tukar';
  bool get isMenunggu => status == statusMenunggu;
  int get jumlahHari => daysBetween(tanggalMulai, tanggalSelesai) + 1;

  String get rekanStatusLabel {
    if (rekanSetuju == true) return 'Rekan sudah setuju';
    if (rekanSetuju == false) return 'Rekan menolak';
    return 'Menunggu persetujuan rekan';
  }

  factory ShiftChangeRequest.fromMap(Map<String, dynamic> map) {
    return ShiftChangeRequest(
      id: map['id'] as String,
      pegawaiId: map['pegawai_id'] as String,
      jenis: (map['jenis'] as String?) ?? 'ubah',
      tanggalMulai: parseDbDate(map['tanggal_mulai'] as String),
      tanggalSelesai: parseDbDate(map['tanggal_selesai'] as String),
      status: (map['status'] as String?) ?? statusMenunggu,
      createdAt: _parseTs(map['created_at']) ?? DateTime.now(),
      shiftTypeIdBaru: map['shift_type_id_baru'] as String?,
      rekanId: map['rekan_id'] as String?,
      rekanSetuju: map['rekan_setuju'] as bool?,
      alasan: map['alasan'] as String?,
      catatanAdmin: map['catatan_admin'] as String?,
      diprosesPada: _parseTs(map['diproses_pada']),
    );
  }
}

/// Saldo cuti tahunan per pegawai per tahun.
class LeaveBalance {
  const LeaveBalance({
    required this.pegawaiId,
    required this.tahun,
    this.jatah = 12,
    this.terpakai = 0,
  });

  final String pegawaiId;
  final int tahun;
  final int jatah;
  final int terpakai;

  int get sisa => jatah - terpakai;

  factory LeaveBalance.fromMap(Map<String, dynamic> map) {
    return LeaveBalance(
      pegawaiId: map['pegawai_id'] as String,
      tahun: (map['tahun'] as num).toInt(),
      jatah: (map['jatah'] as num?)?.toInt() ?? 12,
      terpakai: (map['terpakai'] as num?)?.toInt() ?? 0,
    );
  }
}

DateTime? _parseTs(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value)?.toLocal();
}
