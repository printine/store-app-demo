import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../storage/storage_service.dart';

class AppSettingsService extends GetxService {
  AppSettingsService(this._storage) {
    _applyCode(_storage.localeCode, updateGetX: false);
  }

  final StorageService _storage;

  final Rx<Locale> locale = const Locale('en', 'US').obs;
  final Rx<String> localeCode = 'en'.obs;

  String get shortLabel => localeCode.value == 'zh_CN' ? '中' : 'EN';

  String get languageName => localeCode.value == 'zh_CN' ? '简体中文' : 'English';

  Future<bool> setLocaleCode(String code) async {
    final normalized = StorageService.normalizeLocaleCode(code);
    if (normalized == null) return false;

    _applyCode(normalized, updateGetX: true);
    return _storage.setLocaleCode(normalized);
  }

  void _applyCode(String code, {required bool updateGetX}) {
    final target =
        code == 'zh_CN' ? const Locale('zh', 'CN') : const Locale('en', 'US');
    localeCode.value = code == 'zh_CN' ? 'zh_CN' : 'en';
    locale.value = target;
    if (updateGetX) {
      // The root app listens to [locale] and rebuilds with this value. Avoid
      // Get.updateLocale's full engine reassemble while keeping `.tr` in sync.
      Get.locale = target;
    }
  }
}
