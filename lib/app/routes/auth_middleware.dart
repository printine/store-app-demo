import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../core/services/session_service.dart';
import 'app_routes.dart';

/// Protects account pages that need a live customer session.
class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (!Get.isRegistered<SessionService>()) return null;
    if (Get.find<SessionService>().isAuthenticated) return null;
    return RouteSettings(
      name: AppRoutes.login,
      arguments: {'returnTo': route},
    );
  }
}
