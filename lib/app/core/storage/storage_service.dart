import 'package:get/get.dart';

import 'preferences_backend.dart';
import 'storage_keys.dart';

/// Owns the validated, non-sensitive preference values.
///
/// Only the interface language is persisted in this foundation. Storage errors
/// and corrupt or future-schema containers degrade to defaults in memory; they
/// never produce a startup error page and never overwrite an unknown newer
/// schema.
class StorageService extends GetxService {
  StorageService(
    this._backend, {
    this.initTimeout = const Duration(seconds: 3),
    this.writeTimeout = const Duration(seconds: 3),
  });

  static const int currentSchemaVersion = 1;
  static const String defaultLocaleCode = 'en';
  static const Set<String> supportedLocaleCodes = {'en', 'zh_CN'};

  final PreferencesBackend _backend;
  final Duration initTimeout;
  final Duration writeTimeout;

  bool _initialised = false;
  bool _futureSchema = false;
  bool _abandonedInit = false;
  String _localeCode = defaultLocaleCode;

  bool get isInitialised => _initialised;
  bool get hasFutureSchema => _futureSchema;
  String get localeCode => _localeCode;

  /// The timeout covers the complete init sequence, including migration writes,
  /// not just the backend's own initialisation call.
  Future<void> init() async {
    _abandonedInit = false;
    final attempt = _initialise();
    try {
      await attempt.timeout(initTimeout);
    } catch (_) {
      _abandonedInit = true;
      _fallbackToMemory();
    }
  }

  Future<void> _initialise() async {
    try {
      await _backend.init();
    } catch (_) {
      if (!_abandonedInit) _fallbackToMemory();
      return;
    }
    if (_abandonedInit) return;

    _initialised = true;

    Object? storedVersion;
    try {
      storedVersion = _backend.read(StorageKeys.schemaVersion);
    } catch (_) {
      if (!_abandonedInit) _fallbackToMemory();
      return;
    }
    if (_abandonedInit) return;

    if (storedVersion is int && storedVersion > currentSchemaVersion) {
      // Unknown newer data is not read, downgraded or overwritten.
      _futureSchema = true;
      _localeCode = defaultLocaleCode;
      return;
    }

    if (storedVersion != null && storedVersion is! int) {
      // A malformed schema marker means the container cannot be trusted. Keep
      // defaults in memory and make a best-effort reset of the marker only.
      _localeCode = defaultLocaleCode;
      try {
        await _backend.write(StorageKeys.schemaVersion, currentSchemaVersion);
      } catch (_) {
        // The session still runs with in-memory defaults.
      }
      if (_abandonedInit) return;
      return;
    }

    final version = storedVersion is int ? storedVersion : 0;
    if (version < currentSchemaVersion) {
      try {
        // Version 1 has no legacy keys to transform. Future migrations should
        // validate the new payload before updating this marker.
        await _backend.write(StorageKeys.schemaVersion, currentSchemaVersion);
      } catch (_) {
        // Reads may still be usable; writes will report their own failure.
      }
      if (_abandonedInit) return;
    }

    try {
      _localeCode = _readValidatedLocale();
    } catch (_) {
      _localeCode = defaultLocaleCode;
    }
  }

  String _readValidatedLocale() {
    final value = _backend.read(StorageKeys.locale);
    if (value is! String) return defaultLocaleCode;
    return normalizeLocaleCode(value) ?? defaultLocaleCode;
  }

  static String? normalizeLocaleCode(String? value) {
    switch (value?.trim()) {
      case 'en':
      case 'en_US':
        return 'en';
      case 'zh':
      case 'zh_CN':
        return 'zh_CN';
      default:
        return null;
    }
  }

  /// Updates the in-memory value even when persistence fails, so the current
  /// session can still switch language.
  ///
  /// Returns true only when the backend's flush barrier completed within
  /// [writeTimeout]. A false result means the choice is effective for this
  /// session but has not been confirmed as persisted.
  Future<bool> setLocaleCode(String code) async {
    final normalized = normalizeLocaleCode(code);
    if (normalized == null) return false;

    _localeCode = normalized;
    if (!_initialised || _futureSchema) return false;

    try {
      await _backend
          .write(StorageKeys.locale, normalized)
          .timeout(writeTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Reads a validated, non-sensitive business value. Returns null when the
  /// container is unavailable or has an unknown newer schema.
  Object? readValue(String key) {
    if (!_initialised || _futureSchema) return null;
    try {
      return _backend.read(key);
    } catch (_) {
      return null;
    }
  }

  /// Writes a non-sensitive business value and waits for the durable barrier.
  /// Returns false when the value is only effective in memory.
  Future<bool> writeValue(String key, Object? value) async {
    if (!_initialised || _futureSchema) return false;
    try {
      await _backend.write(key, value).timeout(writeTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeValue(String key) async {
    if (!_initialised || _futureSchema) return false;
    try {
      await _backend.remove(key).timeout(writeTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _fallbackToMemory() {
    _initialised = false;
    _futureSchema = false;
    _localeCode = defaultLocaleCode;
  }
}
