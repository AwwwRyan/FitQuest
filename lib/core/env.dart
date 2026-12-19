/// Config baked in as defaults so a plain `flutter run` works (D-046).
/// None of these are secrets: the publishable key is public by design and every
/// table is protected by RLS; the Google ID is a public client ID.
/// Override any of them with --dart-define (e.g. to point at a separate production project).
class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://utvjanujhmmktjimvcno.supabase.co',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_pckCEtxfNmVfQPlLXaacyw_aWD9A5LN',
  );

  /// OAuth *Web* client ID from Google Cloud (used as serverClientId).
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '474429077813-o292kig2jb7rgpob59ogkfjhnqaa4f9n.apps.googleusercontent.com',
  );

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      googleWebClientId.isNotEmpty;
}
