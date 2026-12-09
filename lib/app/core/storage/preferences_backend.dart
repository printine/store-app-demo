import 'dart:async';

import 'package:get_storage/get_storage.dart';

/// Minimal key/value boundary so storage failure and migration behaviour can be
/// tested without the plugin.
abstract interface class PreferencesBackend {
  Future<void> init();
  Object? read(String key);

  /// Completes only when the backend has attempted a durable write; a normal
  /// completion is not a promise that a queued write succeeded.
  Future<void> write(String key, Object? value);
  Future<void> remove(String key);
}

/// GetStorage adapter with an explicit flush barrier.
///
/// GetStorage 2.1.1's `write` and `remove` only enqueue a flush in a later
/// microtask. The Future returned by the package therefore says nothing about
/// the disk write: queue errors are also delivered without a listener. This
/// adapter keeps the approved package untouched, serializes operations, waits
/// for a no-op job behind the queued flush, and captures errors from that
/// package-owned asynchronous chain in a guarded zone.
///
/// If the queue does not reach the barrier within [flushTimeout] (for example
/// because GetStorage's queue caught an `Error` and wedged), the write is
/// reported as failed. No persistence success is claimed in that case.
class GetStorageBackend implements PreferencesBackend {
  GetStorageBackend(
    String container, {
    String? path,
    this.flushTimeout = const Duration(seconds: 2),
    this.initTimeout = const Duration(seconds: 3),
  })  : _container = container,
        _path = path;

  final String _container;
  final String? _path;
  final Duration flushTimeout;
  final Duration initTimeout;

  Future<void> _tail = Future<void>.value();

  @override
  Future<void> init() {
    // GetStorage's init/corruption recovery can start unawaited backup and
    // recovery flush work. Create and initialize the box inside the same guard
    // so those late errors cannot escape to the root zone.
    return _guarded(
      () async {
        final box = _path == null ? null : GetStorage(_container, _path);
        final ready = box == null
            ? await GetStorage.init(_container)
            : await box.initStorage;
        if (!ready) {
          throw StateError('GetStorage could not be initialized');
        }
      },
      timeout: initTimeout,
      timeoutMessage: 'GetStorage initialization did not complete',
    );
  }

  GetStorage get _box => GetStorage(_container);

  @override
  Object? read(String key) => _box.read<Object?>(key);

  @override
  Future<void> write(String key, Object? value) {
    return _serialize(
      () => _guarded(
        () => _box.write(key, value),
        timeout: flushTimeout,
        timeoutMessage: 'GetStorage flush did not complete',
        awaitQueueBarrier: true,
      ),
    );
  }

  @override
  Future<void> remove(String key) {
    return _serialize(
      () => _guarded(
        () => _box.remove(key),
        timeout: flushTimeout,
        timeoutMessage: 'GetStorage flush did not complete',
        awaitQueueBarrier: true,
      ),
    );
  }

  Future<void> _serialize(Future<void> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _guarded(
    Future<void> Function() operation, {
    required Duration timeout,
    required String timeoutMessage,
    bool awaitQueueBarrier = false,
  }) {
    final completion = Completer<void>();
    Object? failure;
    StackTrace? failureStack;

    void fail(Object error, StackTrace stack) {
      failure ??= error;
      failureStack ??= stack;
      if (!completion.isCompleted) {
        completion.completeError(error, stack);
      }
    }

    void succeed() {
      if (!completion.isCompleted) completion.complete();
    }

    runZonedGuarded(() {
      unawaited(() async {
        try {
          await operation();
          // Yield once so GetStorage's newly scheduled work can report a
          // failure into this guarded zone, including init/recovery callbacks.
          await Future<void>.delayed(Duration.zero);
          if (awaitQueueBarrier) {
            // GetStorage schedules its queue insertion in a microtask. Let that
            // run before adding the barrier, otherwise the barrier could run
            // ahead of the real flush.
            await _box.queue.add<void>(() async {});
            // Give a queued flush failure one turn to reach the zone handler
            // before declaring success.
            await Future<void>.delayed(Duration.zero);
          }
          if (failure == null) succeed();
        } catch (error, stack) {
          fail(error, stack);
        }
      }());
    }, fail);

    return completion.future.timeout(
      timeout,
      onTimeout: () => throw TimeoutException(timeoutMessage, timeout),
    );
  }
}
