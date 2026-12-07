/// Build-time configuration.
///
/// The portal URL is the address guests already use. The Wi-Fi password is
/// injected at build time (`--dart-define=WIFI_PASSWORD=...`) so it never has
/// to live in the public source tree; the app also refreshes it from the
/// portal's `/api/wifi` once it is online, so a password change on the hotspot
/// reaches installed copies without a rebuild.
class Config {
  const Config._();

  static const String portalUrl = String.fromEnvironment(
    'PORTAL_URL',
    defaultValue: 'http://192.168.137.1:8080',
  );

  static const String wifiSsid = String.fromEnvironment(
    'WIFI_SSID',
    defaultValue: 'ANNAN-WiFi',
  );

  static const String wifiPassword = String.fromEnvironment(
    'WIFI_PASSWORD',
    defaultValue: '',
  );

  static const String repo = '01annanogero-coder/annan-wifi-app';

  static const String repoUrl = 'https://github.com/$repo';

  static const String releasesUrl = '$repoUrl/releases/latest';

  /// Injected by the release script so Settings can show the build version
  /// without a plugin.
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );
}
