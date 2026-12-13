/// Konfigurasi koneksi Supabase.
///
/// Project URL dan publishable/anon key aman diletakkan di kode aplikasi web
/// karena akses data tetap dibatasi oleh Row Level Security di database.
/// JANGAN pernah menaruh service_role / secret key di sini.
class AppConfig {
  static const String supabaseUrl = 'https://rdecltzonhulvkunrveb.supabase.co';

  /// Ganti dengan publishable key (sb_publishable_...) atau anon key dari
  /// Supabase: Project Settings > API Keys.
  static const String supabaseAnonKey = 'sb_publishable_EsV6EZ9rOhceeadAOxR6cg_tw7ppCfd';

  static bool get isConfigured => !supabaseAnonKey.startsWith('TEMPEL_');
}
