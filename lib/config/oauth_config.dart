/// Public Google OAuth Client ID configuration for the Shiromeda mobile/web app.
///
/// IMPORTANT SECURITY RULE:
/// Never place OAuth client secrets inside Flutter client code.
/// Only public OAuth Client IDs belong here; ID token signature/audience
/// verification happens strictly on the Next.js backend.
///
/// Configure at build/run time via:
/// `flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=<web-client-id>`
abstract final class OAuthConfig {
  static const String _envWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  static const String _envAndroidClientId = String.fromEnvironment(
    'GOOGLE_ANDROID_CLIENT_ID',
    defaultValue: '',
  );

  static const String _envIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue: '',
  );

  /// Configured public Web OAuth Client ID (used as `serverClientId` on
  /// Android/iOS so `GoogleSignIn` issues an ID token whose `aud` matches
  /// `GOOGLE_CLIENT_ID` on the Next.js backend).
  static const String defaultWebClientId =
      '873658549461-sp71v6m7je6bnb5oqhmrk4gpspgrhukh.apps.googleusercontent.com';

  static String get webClientId =>
      _envWebClientId.isNotEmpty ? _envWebClientId : defaultWebClientId;

  static String get androidClientId => _envAndroidClientId.isNotEmpty
      ? _envAndroidClientId
      : '873658549461-baq4i18e9vliopqj35iv38v2rafd8271.apps.googleusercontent.com';

  static String get iosClientId => _envIosClientId;

  static bool get isConfigured => webClientId.isNotEmpty;
}
