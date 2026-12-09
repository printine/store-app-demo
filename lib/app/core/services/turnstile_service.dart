import 'dart:convert';
import 'dart:math';

import '../config/api_endpoints.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';

enum VerificationAction {
  login('customer_login'),
  registration('customer_registration');

  const VerificationAction(this.value);
  final String value;
}

abstract interface class HumanVerification {
  Future<String?> tokenFor(VerificationAction action);
}

typedef VerificationPresenter = Future<String?> Function(
    VerificationChallenge challenge);

/// One submission, one action, one fresh token. Nothing is persisted.
class TurnstileService implements HumanVerification {
  TurnstileService(this._api, {VerificationPresenter? present})
      : _present = present;

  final ApiClient _api;
  final VerificationPresenter? _present;
  bool _busy = false;

  @override
  Future<String?> tokenFor(VerificationAction action) async {
    if (_busy) throw const VerificationException('failed');
    _busy = true;
    try {
      final config = await _api.getJson(ApiEndpoints.turnstileConfig,
          queryParameters: {'action': action.value});
      if (config['action'] != action.value ||
          config['required'] is! bool ||
          config['mode'] != 'managed') {
        throw const VerificationException('unavailable');
      }
      if (config['required'] == false) return null;
      final key = config['siteKey'];
      if (key is! String ||
          !RegExp(r'^[A-Za-z0-9_-]{16,100}$').hasMatch(key) ||
          _present == null) {
        throw const VerificationException('unavailable');
      }
      final random = Random.secure();
      final state = List.generate(
              16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
          .join();
      final challenge = VerificationChallenge(
          origin: _api.apiOrigin, action: action, state: state);
      final token = await _present(challenge);
      if (token == null) throw const VerificationException('cancelled');
      if (!VerificationChallenge.validToken(token)) {
        throw const VerificationException('failed');
      }
      return token;
    } on VerificationException {
      rethrow;
    } catch (_) {
      throw const VerificationException('unavailable');
    } finally {
      _busy = false;
    }
  }
}

class VerificationChallenge {
  const VerificationChallenge(
      {required this.origin, required this.action, required this.state});

  final Uri origin;
  final VerificationAction action;
  final String state;

  Uri page({bool chinese = false}) =>
      origin.resolve(ApiEndpoints.turnstileApp).replace(queryParameters: {
        'action': action.value,
        'state': state,
        'lang': chinese ? 'zh-CN' : 'en',
      });

  static bool validToken(String value) =>
      value.isNotEmpty &&
      value.length <= 2048 &&
      !RegExp(r'[\s\x00-\x1f\x7f]').hasMatch(value);

  /// Ignore unrelated/stale bridge events. Unknown statuses never mean success.
  String? readMessage(String message) {
    if (message.length > 4096) return null;
    dynamic data;
    try {
      data = jsonDecode(message);
    } catch (_) {
      return null;
    }
    if (data is! Map ||
        data['version'] != 1 ||
        data['state'] != state ||
        data['action'] != action.value) return null;
    if (data['status'] == 'success') {
      final token = data['token'];
      if (token is String && validToken(token)) return token;
      throw const VerificationException('failed');
    }
    if (data['status'] == 'error') {
      final reason = data['reason'];
      throw VerificationException(
          const {'failed', 'expired', 'timeout', 'unavailable'}.contains(reason)
              ? reason as String
              : 'failed');
    }
    return null;
  }

  bool allowsNavigation(Uri uri, {required bool mainFrame}) {
    if (mainFrame) {
      return uri.scheme == 'https' &&
          uri.origin == origin.origin &&
          uri.path == ApiEndpoints.turnstileApp &&
          uri.queryParameters['action'] == action.value &&
          uri.queryParameters['state'] == state &&
          uri.userInfo.isEmpty;
    }
    return uri.toString() == 'about:blank' ||
        uri.toString() == 'about:srcdoc' ||
        uri.scheme == 'https' &&
            uri.userInfo.isEmpty &&
            (uri.origin == origin.origin ||
                uri.host == 'challenges.cloudflare.com' && uri.port == 443);
  }
}
