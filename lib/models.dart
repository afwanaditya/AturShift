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
    this.companyId,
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

  /// Perusahaan tempat pengguna terdaftar (null = belum terikat perusahaan).
  final String? companyId;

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
      companyId: map['company_id'] as String?,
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

/// Data wajah terdaftar milik pegawai.
class FaceProfile {
  const FaceProfile({
    required this.pegawaiId,
    required this.descriptor,
    this.fotoPath,
    this.updatedAt,
  });

  final String pegawaiId;

  /// 128 angka pengenal wajah.
  final List<double> descriptor;
  final String? fotoPath;
  final DateTime? updatedAt;

  factory FaceProfile.fromMap(Map<String, dynamic> map) {
    final raw = map['descriptor'];
    return FaceProfile(
      pegawaiId: map['pegawai_id'] as String,
      descriptor: raw is List
          ? [for (final v in raw) (v as num).toDouble()]
          : const <double>[],
      fotoPath: map['foto_path'] as String?,
      updatedAt: _parseTs(map['updated_at']),
    );
  }
}

/// Satu catatan absensi (satu pegawai, satu tanggal).
class Attendance {
  const Attendance({
    required this.id,
    required this.pegawaiId,
    required this.tanggal,
    this.scheduleId,
    this.jamMasuk,
    this.jamKeluar,
    this.fotoMasukPath,
    this.fotoKeluarPath,
    this.skorMasuk,
    this.skorKeluar,
  });

  final String id;
  final String pegawaiId;
  final DateTime tanggal;
  final String? scheduleId;
  final DateTime? jamMasuk;
  final DateTime? jamKeluar;
  final String? fotoMasukPath;
  final String? fotoKeluarPath;

  /// Jarak wajah saat absen (semakin kecil semakin cocok).
  final double? skorMasuk;
  final double? skorKeluar;

  /// Durasi kerja aktual, atau null bila belum absen keluar.
  Duration? get durasi {
    final a = jamMasuk;
    final b = jamKeluar;
    if (a == null || b == null) return null;
    final d = b.difference(a);
    return d.isNegative ? Duration.zero : d;
  }

  factory Attendance.fromMap(Map<String, dynamic> map) {
    return Attendance(
      id: map['id'] as String,
      pegawaiId: map['pegawai_id'] as String,
      tanggal: parseDbDate(map['tanggal'] as String),
      scheduleId: map['schedule_id'] as String?,
      jamMasuk: _parseTs(map['jam_masuk']),
      jamKeluar: _parseTs(map['jam_keluar']),
      fotoMasukPath: map['foto_masuk_path'] as String?,
      fotoKeluarPath: map['foto_keluar_path'] as String?,
      skorMasuk: (map['skor_wajah_masuk'] as num?)?.toDouble(),
      skorKeluar: (map['skor_wajah_keluar'] as num?)?.toDouble(),
    );
  }
}

// ---------------------------------------------------------------------
// Multi-perusahaan
// ---------------------------------------------------------------------

/// Informasi paket langganan (tampilan saja; batas sebenarnya dari database).
class PaketInfo {
  const PaketInfo({
    required this.kode,
    required this.nama,
    required this.maksPegawai,
    required this.trial,
    required this.keterangan,
  });

  final String kode;
  final String nama;
  final int maksPegawai;

  /// Paket berbayar dimulai dengan uji coba 14 hari.
  final bool trial;
  final String keterangan;
}

const daftarPaket = <PaketInfo>[
  PaketInfo(
    kode: 'gratis',
    nama: 'Gratis',
    maksPegawai: 10,
    trial: false,
    keterangan: 'Untuk usaha kecil yang baru mulai.',
  ),
  PaketInfo(
    kode: 'pro',
    nama: 'Pro',
    maksPegawai: 50,
    trial: true,
    keterangan: 'Untuk usaha dengan beberapa outlet.',
  ),
  PaketInfo(
    kode: 'bisnis',
    nama: 'Bisnis',
    maksPegawai: 200,
    trial: true,
    keterangan: 'Untuk perusahaan dengan banyak pegawai.',
  ),
];

PaketInfo paketInfo(String kode) =>
    daftarPaket.firstWhere((p) => p.kode == kode, orElse: () => daftarPaket.first);

/// Perusahaan pelanggan AturShift.
class Company {
  const Company({
    required this.id,
    required this.nama,
    required this.paket,
    required this.statusLangganan,
    required this.maksPegawai,
    this.berlanggananSampai,
    this.createdAt,
  });

  final String id;
  final String nama;

  /// 'gratis' | 'pro' | 'bisnis'
  final String paket;

  /// 'trial' | 'aktif' | 'berakhir'
  final String statusLangganan;
  final int maksPegawai;
  final DateTime? berlanggananSampai;
  final DateTime? createdAt;

  String get paketLabel => paketInfo(paket).nama;

  String get statusLabel {
    switch (statusLangganan) {
      case 'trial':
        return 'Uji coba';
      case 'berakhir':
        return 'Berakhir';
      default:
        return 'Aktif';
    }
  }

  factory Company.fromMap(Map<String, dynamic> map) {
    final paket = (map['paket'] as String?) ?? 'gratis';
    final sampai = map['berlangganan_sampai'] as String?;
    return Company(
      id: map['id'] as String,
      nama: (map['nama'] as String?) ?? 'Perusahaan',
      paket: paket,
      statusLangganan: (map['status_langganan'] as String?) ?? 'aktif',
      maksPegawai: (map['maks_pegawai'] as num?)?.toInt() ?? paketInfo(paket).maksPegawai,
      berlanggananSampai: sampai == null ? null : parseDbDate(sampai),
      createdAt: _parseTs(map['created_at']),
    );
  }
}

/// Undangan pegawai yang menunggu login Google pertama.
class EmployeeInvite {
  const EmployeeInvite({
    required this.id,
    required this.companyId,
    required this.email,
    required this.role,
    this.nama,
    this.jabatan,
    this.outletId,
    this.createdAt,
  });

  final String id;
  final String companyId;
  final String email;

  /// 'admin' | 'pegawai'
  final String role;
  final String? nama;
  final String? jabatan;
  final String? outletId;
  final DateTime? createdAt;

  bool get isAdmin => role == 'admin';

  String get displayName {
    final n = nama;
    return (n == null || n.trim().isEmpty) ? email : n;
  }

  factory EmployeeInvite.fromMap(Map<String, dynamic> map) {
    return EmployeeInvite(
      id: map['id'] as String,
      companyId: map['company_id'] as String,
      email: (map['email'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'pegawai',
      nama: map['nama'] as String?,
      jabatan: map['jabatan'] as String?,
      outletId: map['outlet_id'] as String?,
      createdAt: _parseTs(map['created_at']),
    );
  }
}

/// Hasil RPC resolve_account().
class AccountStatus {
  const AccountStatus({required this.status, this.email});

  /// 'ready' | 'joined' | 'unregistered'
  final String status;
  final String? email;

  bool get isUnregistered => status == 'unregistered';
  bool get isJoined => status == 'joined';
}
