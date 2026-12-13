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

  static Future<void> addOutlet({required String nama, String? alamat}) async {
    await _db.from('outlets').insert({
      'nama': nama,
      if (alamat != null && alamat.isNotEmpty) 'alamat': alamat,
    });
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
