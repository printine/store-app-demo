import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/config/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/turnstile_service.dart';
import '../../theme/app_colors.dart';

Future<String?> showVerificationChallenge(
    VerificationChallenge challenge) async {
  final context = Get.overlayContext;
  if (context == null) throw const VerificationException('unavailable');
  FocusManager.instance.primaryFocus?.unfocus();
  final outcome = await showModalBottomSheet<_Outcome>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.paper,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => FractionallySizedBox(
      heightFactor: .65,
      child: _VerificationSheet(challenge: challenge),
    ),
  );
  if (outcome?.error != null) throw outcome!.error!;
  return outcome?.token;
}

class _Outcome {
  const _Outcome({this.token, this.error});
  final String? token;
  final VerificationException? error;
}

class _VerificationSheet extends StatefulWidget {
  const _VerificationSheet({required this.challenge});
  final VerificationChallenge challenge;
  @override
  State<_VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends State<_VerificationSheet> {
  WebViewController? _web;
  Timer? _timer;
  bool _done = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 120),
        () => _finish(const _Outcome(error: VerificationException('timeout'))));
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final challenge = widget.challenge;
      final web = WebViewController();
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setBackgroundColor(AppColors.paper);
      await web.addJavaScriptChannel('PrintineVerification',
          onMessageReceived: (message) {
        if (!mounted || _done) return;
        try {
          final token = challenge.readMessage(message.message);
          if (token != null) _finish(_Outcome(token: token));
        } on VerificationException catch (error) {
          _finish(_Outcome(error: error));
        }
      });
      await web.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          final allowed = uri != null &&
              challenge.allowsNavigation(uri, mainFrame: request.isMainFrame);
          if (!allowed && request.isMainFrame) {
            _finish(
                const _Outcome(error: VerificationException('unavailable')));
          }
          return allowed
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onPageFinished: (_) {
          if (mounted && !_done) setState(() => _loaded = true);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true) {
            _finish(
                const _Outcome(error: VerificationException('unavailable')));
          }
        },
        onHttpError: (error) {
          if (error.request?.uri.path == ApiEndpoints.turnstileApp &&
              (error.response?.statusCode ?? 200) >= 400) {
            _finish(
                const _Outcome(error: VerificationException('unavailable')));
          }
        },
      ));
      if (!mounted || _done) return;
      setState(() => _web = web);
      // No account token, credentials or customer cookies are copied to WebView.
      await web.loadRequest(
          challenge.page(chinese: Get.locale?.languageCode == 'zh'));
    } catch (_) {
      _finish(const _Outcome(error: VerificationException('unavailable')));
    }
  }

  void _finish(_Outcome result) {
    if (!mounted || _done || ModalRoute.of(context)?.isCurrent != true) return;
    _done = true;
    _timer?.cancel();
    Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    _done = true;
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(children: [
              Expanded(
                  child: Text('verification.title'.tr,
                      style: Theme.of(context).textTheme.titleMedium)),
              IconButton(
                  tooltip: 'common.back'.tr,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close)),
            ]),
          ),
          Expanded(
            child: Stack(children: [
              if (_web != null) WebViewWidget(controller: _web!),
              if (!_loaded)
                const Positioned.fill(
                    child: ColoredBox(
                        color: AppColors.paper,
                        child: Center(child: CircularProgressIndicator()))),
            ]),
          ),
        ]),
      );
}
