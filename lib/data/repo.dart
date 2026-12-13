import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../utils/dates.dart';

/// Semua query Supabase di satu tempat.
///
/// Sengaja tidak memakai embedded join (profiles punya beberapa FK ke tabel
/// yang sama). Data profil/shift diambil terpisah lalu digabung di Flutter.
class Repo {
  Repo._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Id pengguna yang sedang login.
  static String get uid => _db.auth.currentUser!.id;

  // ------------------------------------------------------------------
  // Master data
  // ------------------------------------------------------------------

  static Future<List<Profile>> profiles() async {
    final rows = await _db.from('profiles').select().order('nama');
    return rows.map(Profile.fromMap).toList();
  }

  static Future<List<Outlet>> outlets() async {
    final rows = await _db.from('outlets').select().order('nama');
    return rows.map(Outlet.fromMap).toList();
  }

  static Future<List<ShiftType>> shiftTypes() async {
    final rows = await _db.from('shift_types').select().order('jam_mulai');
    return rows.map(ShiftType.fromMap).toList();
  }

  static Future<void> updateProfile(String id, Map<String, dynamic> values) async {
    await _db.from('profiles').update(values).eq('id', id);
  }

  static Future<Profile?> profile(String id) async {
    final row = await _db.from('profiles').select().eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromMap(row);
  }

  static Future<void> addOutlet({
    required String companyId,
    required String nama,
    String? alamat,
  }) async {
    await _db.from('outlets').insert({
      'company_id': companyId,
      'nama': nama,
      if (alamat != null && alamat.isNotEmpty) 'alamat': alamat,
    });
  }

  // ------------------------------------------------------------------
  // Perusahaan, akun, dan undangan
  // ------------------------------------------------------------------

  /// RPC resolve_account(): status akun Google yang sedang login.
  static Future<AccountStatus> resolveAccount() async {
    dynamic res = await _db.rpc('resolve_account');
    if (res is String) res = jsonDecode(res);
    if (res is List && res.isNotEmpty) res = res.first;
    if (res is! Map) {
      throw Exception('Status akun tidak dikenali. Coba lagi.');
    }
    return AccountStatus(
      status: (res['status'] as String?) ?? 'unregistered',
      email: res['email'] as String?,
    );
  }

  /// RPC register_company(): membuat perusahaan dan menjadikan pengguna admin.
  static Future<String> registerCompany({
    required String nama,
    required String outlet,
    required String paket,
  }) async {
    final res = await _db.rpc('register_company', params: {
      'p_nama': nama,
      'p_outlet': outlet,
      'p_paket': paket,
    });
    return res.toString();
  }

  /// RPC change_plan(): ubah paket langganan (simulasi, tanpa pembayaran).
  static Future<void> changePlan(String paket) async {
    await _db.rpc('change_plan', params: {'p_paket': paket});
  }

  static Future<Company?> company(String id) async {
    final row = await _db.from('companies').select().eq('id', id).maybeSingle();
    return row == null ? null : Company.fromMap(row);
  }

  /// Perusahaan milik pengguna yang sedang login.
  static Future<Company?> getMyCompany() async {
    final me = await profile(uid);
    final id = me?.companyId;
    if (id == null) return null;
    return company(id);
  }

  static Future<List<EmployeeInvite>> invites() async {
    final rows = await _db
        .from('employee_invites')
        .select()
        .order('created_at', ascending: false);
    return rows.map(EmployeeInvite.fromMap).toList();
  }

  static Future<void> createInvite({
    required String companyId,
    required String email,
    String? nama,
    String? jabatan,
    String? outletId,
    String role = 'pegawai',
  }) async {
    await _db.from('employee_invites').insert({
      'company_id': companyId,
      'email': email.trim().toLowerCase(),
      'nama': nama,
      'jabatan': jabatan,
      'outlet_id': outletId,
      'role': role,
      'diundang_oleh': uid,
    });
  }

  static Future<void> deleteInvite(String id) async {
    await _db.from('employee_invites').delete().eq('id', id);
  }

  /// Keluarkan pegawai dari perusahaan (trigger mengatur sisanya).
  static Future<void> removeFromCompany(String pegawaiId) async {
    await _db.from('profiles').update({'company_id': null}).eq('id', pegawaiId);
  }

  // ------------------------------------------------------------------
  // Jadwal
  // ------------------------------------------------------------------

  static Future<List<Schedule>> schedules(
    DateTime from,
    DateTime to, {
    String? pegawaiId,
    List<String>? pegawaiIds,
    String? status,
  }) async {
    PostgrestFilterBuilder<PostgrestList> build() {
      var q = _db
          .from('schedules')
          .select()
          .gte('tanggal', dbDate(from))
          .lte('tanggal', dbDate(to));
      if (pegawaiId != null) q = q.eq('pegawai_id', pegawaiId);
      if (pegawaiIds != null) q = q.inFilter('pegawai_id', pegawaiIds);
      if (status != null) q = q.eq('status', status);
      return q;
    }

    // Ambil per halaman agar tidak terpotong batas baris PostgREST.
    const pageSize = 1000;
    final result = <Schedule>[];
    for (var offset = 0;; offset += pageSize) {
      final rows = await build()
          .order('tanggal')
          .order('pegawai_id')
          .range(offset, offset + pageSize - 1);
      result.addAll(rows.map(Schedule.fromMap));
      if (rows.length < pageSize) break;
    }
    return result;
  }

  /// Upsert banyak baris jadwal sekaligus (dipecah per 500 baris).
  static Future<void> upsertSchedules(List<Map<String, dynamic>> rows) async {
    const chunk = 500;
    for (var i = 0; i < rows.length; i += chunk) {
      final end = (i + chunk < rows.length) ? i + chunk : rows.length;
      await _db
          .from('schedules')
          .upsert(rows.sublist(i, end), onConflict: 'pegawai_id,tanggal');
    }
  }

  static Map<String, dynamic> scheduleRow({
    required String pegawaiId,
    required DateTime tanggal,
    required String? shiftTypeId,
  }) {
    return {
      'pegawai_id': pegawaiId,
      'tanggal': dbDate(tanggal),
      'shift_type_id': shiftTypeId,
      'status': shiftTypeId == null ? 'libur' : 'kerja',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  static Future<void> deleteSchedule(String pegawaiId, DateTime tanggal) async {
    await _db
        .from('schedules')
        .delete()
        .eq('pegawai_id', pegawaiId)
        .eq('tanggal', dbDate(tanggal));
  }

  // ------------------------------------------------------------------
  // Saldo cuti
  // ------------------------------------------------------------------

  static Future<LeaveBalance> leaveBalance(String pegawaiId, int tahun) async {
    final row = await _db
        .from('leave_balances')
        .select()
        .eq('pegawai_id', pegawaiId)
        .eq('tahun', tahun)
        .maybeSingle();
    if (row == null) return LeaveBalance(pegawaiId: pegawaiId, tahun: tahun);
    return LeaveBalance.fromMap(row);
  }

  // ------------------------------------------------------------------
  // Pengajuan cuti
  // ------------------------------------------------------------------

  static Future<List<LeaveRequest>> leaveRequests({
    String? pegawaiId,
    bool onlyPending = false,
  }) async {
    var q = _db.from('leave_requests').select();
    if (pegawaiId != null) q = q.eq('pegawai_id', pegawaiId);
    if (onlyPending) q = q.eq('status', statusMenunggu);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(LeaveRequest.fromMap).toList();
  }

  static Future<void> createLeaveRequest({
    required String jenis,
    required DateTime mulai,
    required DateTime selesai,
    String? alasan,
  }) async {
    await _db.from('leave_requests').insert({
      'pegawai_id': uid,
      'jenis': jenis,
      'tanggal_mulai': dbDate(mulai),
      'tanggal_selesai': dbDate(selesai),
      'alasan': alasan,
      'status': statusMenunggu,
    });
  }

  static Future<void> setLeaveStatus(
    String id,
    String status, {
    String? catatanAdmin,
  }) async {
    await _db.from('leave_requests').update({
      'status': status,
      if (catatanAdmin != null) 'catatan_admin': catatanAdmin,
    }).eq('id', id);
  }

  // ------------------------------------------------------------------
  // Pengajuan ubah / tukar shift
  // ------------------------------------------------------------------

  static Future<List<ShiftChangeRequest>> shiftRequests({
    String? pegawaiId,
    bool onlyPending = false,
  }) async {
    var q = _db.from('shift_change_requests').select();
    if (pegawaiId != null) q = q.eq('pegawai_id', pegawaiId);
    if (onlyPending) q = q.eq('status', statusMenunggu);
    final rows = await q.order('created_at', ascending: false);
    return rows.map(ShiftChangeRequest.fromMap).toList();
  }

  /// Ajakan tukar shift untuk [rekanId] yang belum dijawab.
  static Future<List<ShiftChangeRequest>> swapInvites(String rekanId) async {
    final rows = await _db
        .from('shift_change_requests')
        .select()
        .eq('rekan_id', rekanId)
        .eq('jenis', 'tukar')
        .eq('status', statusMenunggu)
        .isFilter('rekan_setuju', null)
        .order('created_at', ascending: false);
    return rows.map(ShiftChangeRequest.fromMap).toList();
  }

  static Future<void> createShiftRequest({
    required String jenis,
    required DateTime mulai,
    required DateTime selesai,
    String? shiftTypeIdBaru,
    String? rekanId,
    String? alasan,
  }) async {
    await _db.from('shift_change_requests').insert({
      'pegawai_id': uid,
      'jenis': jenis,
      'tanggal_mulai': dbDate(mulai),
      'tanggal_selesai': dbDate(selesai),
      'shift_type_id_baru': jenis == 'ubah' ? shiftTypeIdBaru : null,
      'rekan_id': jenis == 'tukar' ? rekanId : null,
      'alasan': alasan,
      'status': statusMenunggu,
    });
  }

  static Future<void> setShiftStatus(
    String id,
    String status, {
    String? catatanAdmin,
  }) async {
    await _db.from('shift_change_requests').update({
      'status': status,
      if (catatanAdmin != null) 'catatan_admin': catatanAdmin,
    }).eq('id', id);
  }

  /// Jawaban rekan atas ajakan tukar shift.
  static Future<void> respondSwap(String id, bool setuju) async {
    await _db
        .from('shift_change_requests')
        .update({'rekan_setuju': setuju}).eq('id', id);
  }

  // ------------------------------------------------------------------
  // Data wajah
  // ------------------------------------------------------------------

  static Future<FaceProfile?> faceProfile(String pegawaiId) async {
    final row = await _db
        .from('face_profiles')
        .select()
        .eq('pegawai_id', pegawaiId)
        .maybeSingle();
    return row == null ? null : FaceProfile.fromMap(row);
  }

  /// Id pegawai yang sudah mendaftarkan wajah (untuk admin).
  static Future<Set<String>> faceRegisteredIds() async {
    final rows = await _db.from('face_profiles').select('pegawai_id');
    return {for (final r in rows) r['pegawai_id'] as String};
  }

  static Future<void> saveFaceProfile({
    required String pegawaiId,
    required List<double> descriptor,
    String? fotoPath,
  }) async {
    await _db.from('face_profiles').upsert({
      'pegawai_id': pegawaiId,
      'descriptor': descriptor,
      'foto_path': fotoPath,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'pegawai_id');
  }

  static Future<void> deleteFaceProfile(String pegawaiId) async {
    await _db.from('face_profiles').delete().eq('pegawai_id', pegawaiId);
  }

  // ------------------------------------------------------------------
  // Foto absensi (bucket privat 'absensi')
  // ------------------------------------------------------------------

  static const _bucket = 'absensi';

  /// Nama file unik di folder milik pengguna, mis.
  /// `<uid>/2026-12-13-masuk-1765612345678.jpg`. Bucket tidak punya policy
  /// update/delete, jadi file tidak pernah ditimpa.
  static String photoPath(String jenis, {DateTime? tanggal}) {
    final d = dbDate(tanggal ?? today());
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '$uid/$d-$jenis-$ts.jpg';
  }

  /// Unggah foto JPEG, mengembalikan path-nya di bucket.
  static Future<String> uploadPhoto(String path, Uint8List bytes) async {
    await _db.storage.from(_bucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false),
        );
    return path;
  }

  /// Signed URL (berlaku 1 jam) untuk melihat foto.
  static Future<String> signedPhotoUrl(String path) {
    return _db.storage.from(_bucket).createSignedUrl(path, 3600);
  }

  /// Signed URL untuk banyak foto sekaligus. Key: path, value: URL.
  static Future<Map<String, String>> signedPhotoUrls(Iterable<String> paths) async {
    final list = paths.toSet().toList();
    if (list.isEmpty) return {};
    // Satu per satu secara paralel; foto yang gagal (mis. terhapus) dilewati.
    final urls = await Future.wait(list.map((p) async {
      try {
        return await signedPhotoUrl(p);
      } catch (_) {
        return null;
      }
    }));
    return {
      for (var i = 0; i < list.length; i++)
        if (urls[i] != null) list[i]: urls[i]!,
    };
  }

  // ------------------------------------------------------------------
  // Absensi
  // ------------------------------------------------------------------

  /// Absensi pada rentang tanggal; milik [pegawaiId], atau semua (admin).
  static Future<List<Attendance>> attendances(
    DateTime from,
    DateTime to, {
    String? pegawaiId,
  }) async {
    PostgrestFilterBuilder<PostgrestList> build() {
      var q = _db
          .from('attendances')
          .select()
          .gte('tanggal', dbDate(from))
          .lte('tanggal', dbDate(to));
      if (pegawaiId != null) q = q.eq('pegawai_id', pegawaiId);
      return q;
    }

    const pageSize = 1000;
    final result = <Attendance>[];
    for (var offset = 0;; offset += pageSize) {
      final rows = await build()
          .order('tanggal')
          .order('pegawai_id')
          .range(offset, offset + pageSize - 1);
      result.addAll(rows.map(Attendance.fromMap));
      if (rows.length < pageSize) break;
    }
    return result;
  }

  /// Absensi terakhir milik [pegawaiId] (berdasarkan jam masuk).
  static Future<Attendance?> lastAttendance(String pegawaiId) async {
    final row = await _db
        .from('attendances')
        .select()
        .eq('pegawai_id', pegawaiId)
        .not('jam_masuk', 'is', null)
        .order('jam_masuk', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Attendance.fromMap(row);
  }

  static Future<void> clockIn({
    required DateTime tanggal,
    String? scheduleId,
    required String fotoPath,
    required double skor,
  }) async {
    try {
      await _db.from('attendances').insert({
        'pegawai_id': uid,
        'tanggal': dbDate(tanggal),
        'schedule_id': scheduleId,
        'jam_masuk': DateTime.now().toUtc().toIso8601String(),
        'foto_masuk_path': fotoPath,
        'skor_wajah_masuk': skor,
      });
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception('Kamu sudah absen masuk hari ini.');
      }
      rethrow;
    }
  }

  static Future<void> clockOut({
    required String attendanceId,
    required String fotoPath,
    required double skor,
  }) async {
    await _db.from('attendances').update({
      'jam_keluar': DateTime.now().toUtc().toIso8601String(),
      'foto_keluar_path': fotoPath,
      'skor_wajah_keluar': skor,
    }).eq('id', attendanceId);
  }

  // ------------------------------------------------------------------
  // Hitungan ringkas
  // ------------------------------------------------------------------

  /// Jumlah pengajuan berstatus menunggu (milik [pegawaiId], atau semua).
  static Future<int> pendingCount({String? pegawaiId}) async {
    var a = _db.from('leave_requests').select('id').eq('status', statusMenunggu);
    var b = _db
        .from('shift_change_requests')
        .select('id')
        .eq('status', statusMenunggu);
    if (pegawaiId != null) {
      a = a.eq('pegawai_id', pegawaiId);
      b = b.eq('pegawai_id', pegawaiId);
    }
    final res = await Future.wait([a, b]);
    return res[0].length + res[1].length;
  }
}
