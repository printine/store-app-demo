import 'package:flutter/services.dart';

/// One scoped credential record. Implementations must not fall back to preferences.
abstract interface class SecureSessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class PlatformSessionStore implements SecureSessionStore {
  PlatformSessionStore(this.scope);

  final String scope;
  static const channel = MethodChannel('dev.printine/session_store');

  @override
  Future<String?> read() =>
      channel.invokeMethod<String>('read', {'scope': scope});

  @override
  Future<void> write(String value) =>
      channel.invokeMethod<void>('write', {'scope': scope, 'value': value});

  @override
  Future<void> delete() =>
      channel.invokeMethod<void>('delete', {'scope': scope});
}
