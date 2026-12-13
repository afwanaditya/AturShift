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
  });

  final String id;
  final String email;
  final String role;
  final String? nama;
  final String? fotoUrl;
  final String? jabatan;
  final String? outletId;

  bool get isAdmin => role == 'admin';

  String get displayName {
    final n = nama;
    if (n == null || n.trim().isEmpty) return email;
    return n;
  }

  String get firstName => displayName.split(' ').first;

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      email: (map['email'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'pegawai',
      nama: map['nama'] as String?,
      fotoUrl: map['foto_url'] as String?,
      jabatan: map['jabatan'] as String?,
      outletId: map['outlet_id'] as String?,
    );
  }
}
