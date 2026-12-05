class AppConstants {
  AppConstants._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://nmczthzqbpkvweshitvv.supabase.co',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_vYowmL1Gqi6IaWDR8Lz7Vw_d9iJzRnt',
  );
  static const animationDuration = Duration(milliseconds: 300);
}
