import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:printine/app/core/services/app_settings_service.dart';
import 'package:printine/app/core/storage/preferences_backend.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  var serial = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('printine_storage_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {
      // GetStorage keeps a RandomAccessFile open for the container. Cleanup is
      // best effort and must not hide the assertion result.
    }
  });

  String nextContainer() =>
      'printine_test_${DateTime.now().microsecondsSinceEpoch}_${serial++}';

  test('real GetStorage write barrier reaches the persisted file', () async {
    final container = nextContainer();
    final backend = GetStorageBackend(
      container,
      path: tempDir.path,
      flushTimeout: const Duration(seconds: 2),
    );
    final service = StorageService(backend);
    await service.init();

    expect(service.isInitialised, isTrue);
    final file = File('${tempDir.path}/$container.gs');
    expect(file.existsSync(), isTrue);
    expect(
      (jsonDecode(file.readAsStringSync()) as Map)[StorageKeys.schemaVersion],
      StorageService.currentSchemaVersion,
    );

    expect(await service.setLocaleCode('zh_CN'), isTrue);

    final persisted = jsonDecode(file.readAsStringSync()) as Map;
    expect(persisted[StorageKeys.locale], 'zh_CN');
    expect(GetStorage(container).read(StorageKeys.locale), 'zh_CN');
  });

  test('real GetStorage init backup failure is bounded and contained',
      () async {
    final container = nextContainer();
    // Force the package's unawaited init backup write to fail while the
    // primary initialization itself can complete.
    Directory('${tempDir.path}/$container.bak').createSync(recursive: true);
    final backend = GetStorageBackend(
      container,
      path: tempDir.path,
      initTimeout: const Duration(seconds: 1),
    );

    final zoneErrors = <Object>[];
    final stopwatch = Stopwatch()..start();
    await runZonedGuarded(() async {
      try {
        await backend.init();
      } catch (_) {
        // A guarded init may conservatively reject after the delayed backup
        // error; the important contract is that it is bounded and contained.
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }, (error, stack) {
      zoneErrors.add(error);
    });
    stopwatch.stop();

    expect(zoneErrors, isEmpty);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('real GetStorage queued flush error is not reported as saved', () async {
    final container = nextContainer();
    final backend = GetStorageBackend(
      container,
      path: tempDir.path,
      flushTimeout: const Duration(milliseconds: 300),
    );
    final service = StorageService(
      backend,
      initTimeout: const Duration(seconds: 2),
      writeTimeout: const Duration(seconds: 1),
    );
    await service.init();
    expect(service.isInitialised, isTrue);

    final settings = AppSettingsService(service);
    final file = File('${tempDir.path}/$container.gs');
    final before = jsonDecode(file.readAsStringSync()) as Map;

    // Injecting through the package's in-memory API leaves an unserializable
    // value in the real container. The next ordinary preference write triggers
    // GetStorage's real queued JSON flush and must be reported as failed.
    GetStorage(container).writeInMemory('test.poison', Object());

    final zoneErrors = <Object>[];
    late bool saved;
    await runZonedGuarded(() async {
      saved = await settings.setLocaleCode('zh_CN');
      // Give late queue/backup errors a chance to escape if the adapter failed
      // to contain them.
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }, (error, stack) {
      zoneErrors.add(error);
    });

    expect(zoneErrors, isEmpty);
    expect(saved, isFalse);
    expect(settings.localeCode.value, 'zh_CN');
    expect(settings.locale.value.languageCode, 'zh');
    expect(service.localeCode, 'zh_CN');

    final after = jsonDecode(file.readAsStringSync()) as Map;
    expect(after[StorageKeys.schemaVersion], before[StorageKeys.schemaVersion]);
    expect(after[StorageKeys.locale], isNot('zh_CN'));

    // The wedged package queue must still return a bounded failure on the next
    // attempt, while the in-session language remains usable.
    final secondSaved =
        await settings.setLocaleCode('en').timeout(const Duration(seconds: 2));
    expect(secondSaved, isFalse);
    expect(settings.localeCode.value, 'en');
    expect(zoneErrors, isEmpty);
  });
}
