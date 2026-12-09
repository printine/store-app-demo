/// Build-time application configuration.
///
/// The API origin is intentionally limited to an HTTPS origin (no path) so a
/// future environment cannot accidentally point requests at a local path or an
/// insecure host. Use `--dart-define=PRINTINE_API_BASE_URL=https://...` to
/// override it.
class AppConfig {
  AppConfig({
    required this.apiOrigin,
    this.environment = const String.fromEnvironment(
      'PRINTINE_ENV',
      defaultValue: 'dev',
    ),
    this.storeId = 'printine',
  }) : assert(apiOrigin.scheme == 'https', 'The API origin must use HTTPS');

  static const String defaultApiOrigin = String.fromEnvironment(
    'PRINTINE_API_BASE_URL',
    defaultValue: 'https://demo.printine.dev',
  );

  final Uri apiOrigin;
  final String environment;
  final String storeId;

  String get storageContainer => 'printine_${environment}_${storeId}_app';

  factory AppConfig.production() {
    return AppConfig(apiOrigin: parseHttpsOrigin(defaultApiOrigin));
  }

  static Uri parseHttpsOrigin(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(
        value,
        'value',
        'Expected an HTTPS origin without a path or query',
      );
    }
    return Uri(
      scheme: 'https',
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    );
  }
}
