import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/store_order.dart';
import '../network/api_exception.dart';
import '../utils/ids.dart';

abstract interface class PaymentBrowser {
  Stream<PaymentBrowserReturn> get returns;
  Future<PaymentBrowserReturn?> takeInitialReturn();
  Future<void> open(Uri url,
      {required void Function() onClosed, bool appReturn = false});
  Future<bool> isForeground();
  Future<void> close();
}

class PaymentBrowserReturn {
  const PaymentBrowserReturn(this.url, {this.browserClosed = false});
  final Uri url;
  final bool browserClosed;
}

class NativePaymentBrowser
    with WidgetsBindingObserver
    implements PaymentBrowser {
  NativePaymentBrowser() {
    channel.setMethodCallHandler(_receive);
  }
  static const channel = MethodChannel('dev.printine/payment_browser');
  final _returns = StreamController<PaymentBrowserReturn>.broadcast(sync: true);
  @override
  Stream<PaymentBrowserReturn> get returns => _returns.stream;
  String? _requestId;
  void Function()? _onClosed;
  bool _paused = false;

  Future<void> _receive(MethodCall call) async {
    if (call.arguments is! Map) return;
    final args = call.arguments as Map;
    if (call.method == 'closed' && args['requestId'] == _requestId) _closed();
    if (call.method == 'returned') {
      final text = args['url'];
      if (text is! String || text.length > 2048) return;
      final url = Uri.tryParse(text);
      if (url == null) return;
      final finished = _requestId != null && args['requestId'] == _requestId;
      if (finished) {
        _requestId = null;
        _onClosed = null;
        WidgetsBinding.instance.removeObserver(this);
      }
      _returns.add(PaymentBrowserReturn(url, browserClosed: finished));
    }
  }

  @override
  Future<PaymentBrowserReturn?> takeInitialReturn() async {
    final text = await channel.invokeMethod<String>('takeReturn');
    if (text == null || text.length > 2048) return null;
    final url = Uri.tryParse(text);
    return url == null ? null : PaymentBrowserReturn(url);
  }

  void _closed() {
    if (_requestId == null) return;
    final callback = _onClosed;
    _requestId = null;
    _onClosed = null;
    WidgetsBinding.instance.removeObserver(this);
    callback?.call();
  }

  @override
  Future<void> open(Uri url,
      {required void Function() onClosed, bool appReturn = false}) async {
    if (safeStripeCheckoutUrl(url.toString()) == null || _requestId != null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final id = uuidV4();
    _requestId = id;
    _onClosed = onClosed;
    _paused = false;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await channel.invokeMethod<void>('open', {
          'url': url.toString(),
          'requestId': id,
          if (appReturn) 'appReturn': true
        });
      } else {
        WidgetsBinding.instance.addObserver(this);
        final mode = await supportsLaunchMode(LaunchMode.inAppBrowserView)
            ? LaunchMode.inAppBrowserView
            : LaunchMode.externalApplication;
        if (!await launchUrl(url,
            mode: mode,
            browserConfiguration:
                const BrowserConfiguration(showTitle: true))) {
          throw const ApiException(ApiFailureKind.network);
        }
      }
    } catch (_) {
      _requestId = null;
      _onClosed = null;
      WidgetsBinding.instance.removeObserver(this);
      rethrow;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _paused = true;
    if (state == AppLifecycleState.resumed && _paused) _closed();
  }

  @override
  Future<bool> isForeground() async {
    final id = _requestId;
    if (id == null) return false;
    if (defaultTargetPlatform != TargetPlatform.iOS) return !_paused;
    final visible =
        await channel.invokeMethod<bool>('isForeground', {'requestId': id});
    return id == _requestId && visible == true;
  }

  @override
  Future<void> close() async {
    final id = _requestId;
    _requestId = null;
    _onClosed = null;
    WidgetsBinding.instance.removeObserver(this);
    if (id != null && defaultTargetPlatform == TargetPlatform.iOS) {
      await channel.invokeMethod<void>('close', {'requestId': id});
    }
  }
}
