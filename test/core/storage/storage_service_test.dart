import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';

import '../../support/fake_preferences_backend.dart';

void main() {
  group('StorageService', () {
    test('writes the current schema and defaults to English', () async {
      final backend = FakePreferencesBackend();
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(service.isInitialised, isTrue);
      expect(
        backend.values[StorageKeys.schemaVersion],
        StorageService.currentSchemaVersion,
      );
    });

    test('valid locale survives a new service instance', () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
          StorageKeys.locale: 'zh_CN',
        },
      );
      final first = StorageService(backend);
      await first.init();
      expect(first.localeCode, 'zh_CN');

      final second = StorageService(backend);
      await second.init();
      expect(second.localeCode, 'zh_CN');
    });

    test('invalid locale falls back safely to English', () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
          StorageKeys.locale: 'fr_FR',
        },
      );
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(backend.values[StorageKeys.locale], 'fr_FR');
    });

    test('unknown future schema is not overwritten', () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: 99,
          StorageKeys.locale: 'zh_CN',
        },
      );
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(service.hasFutureSchema, isTrue);
      expect(await service.setLocaleCode('zh_CN'), isFalse);
      expect(backend.values[StorageKeys.schemaVersion], 99);
      expect(backend.values[StorageKeys.locale], 'zh_CN');
    });

    test('corrupt schema falls back in memory and resets the marker', () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: 'not-an-int',
          StorageKeys.locale: 'zh_CN',
        },
      );
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(
        backend.values[StorageKeys.schemaVersion],
        StorageService.currentSchemaVersion,
      );
    });

    test('initialization failure keeps the app running in memory', () async {
      final backend = FakePreferencesBackend()..failInit = true;
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(service.isInitialised, isFalse);
      expect(await service.setLocaleCode('zh_CN'), isFalse);
      expect(service.localeCode, 'zh_CN');
    });

    test('write failure falls back for the session and does not persist',
        () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
        },
      )..failWriteKeys.add(StorageKeys.locale);
      final service = StorageService(backend);
      await service.init();

      expect(await service.setLocaleCode('zh_CN'), isFalse);
      expect(service.localeCode, 'zh_CN');

      final relaunched = StorageService(backend);
      await relaunched.init();
      expect(relaunched.localeCode, 'en');
    });

    test('read failure falls back without throwing', () async {
      final backend = FakePreferencesBackend()..failReads = true;
      final service = StorageService(backend);
      await service.init();

      expect(service.localeCode, 'en');
      expect(service.isInitialised, isFalse);
    });

    test('rejects unsupported locale codes without changing in-memory value',
        () async {
      final backend = FakePreferencesBackend();
      final service = StorageService(backend);
      await service.init();

      expect(await service.setLocaleCode('fr'), isFalse);
      expect(service.localeCode, 'en');
    });

    test('init timeout also bounds migration writes and ignores late work',
        () async {
      final gate = Completer<void>();
      final backend = FakePreferencesBackend()
        ..writeGates[StorageKeys.schemaVersion] = gate.future;
      final service = StorageService(
        backend,
        initTimeout: const Duration(milliseconds: 100),
      );

      await service.init().timeout(const Duration(seconds: 1));

      expect(service.isInitialised, isFalse);
      expect(service.localeCode, 'en');
      expect(await service.setLocaleCode('zh_CN'), isFalse);
      expect(service.localeCode, 'zh_CN');

      gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(service.isInitialised, isFalse);
      expect(service.localeCode, 'zh_CN');
    });

    test('locale write timeout reports not persisted but keeps the session',
        () async {
      final backend = FakePreferencesBackend(
        initial: {
          StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
        },
      );
      final gate = Completer<void>();
      backend.writeGates[StorageKeys.locale] = gate.future;
      final service = StorageService(
        backend,
        writeTimeout: const Duration(milliseconds: 100),
      );
      await service.init();

      final saved = await service
          .setLocaleCode('zh_CN')
          .timeout(const Duration(seconds: 1));

      expect(saved, isFalse);
      expect(service.localeCode, 'zh_CN');

      gate.complete();
      await Future<void>.delayed(Duration.zero);
    });
  });
}
