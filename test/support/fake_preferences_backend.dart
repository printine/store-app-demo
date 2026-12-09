import 'package:printine/app/core/storage/preferences_backend.dart';

class FakePreferencesBackend implements PreferencesBackend {
  FakePreferencesBackend({Map<String, Object?>? initial})
      : values = {...?initial};

  final Map<String, Object?> values;
  final Set<String> failWriteKeys = {};
  final Map<String, Future<void>> writeGates = {};
  bool failInit = false;
  bool failReads = false;
  int initCalls = 0;

  @override
  Future<void> init() async {
    initCalls++;
    if (failInit) throw StateError('init failed');
  }

  @override
  Object? read(String key) {
    if (failReads) throw StateError('read failed');
    return values[key];
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  Future<void> write(String key, Object? value) async {
    final gate = writeGates[key];
    if (gate != null) await gate;
    if (failWriteKeys.contains('*') || failWriteKeys.contains(key)) {
      throw StateError('write failed');
    }
    values[key] = value;
  }
}
