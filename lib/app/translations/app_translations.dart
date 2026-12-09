import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'en_us.dart';
import 'zh_cn.dart';

class AppTranslations extends Translations {
  static const Locale english = Locale('en', 'US');
  static const Locale simplifiedChinese = Locale('zh', 'CN');

  static const List<Locale> supportedLocales = [english, simplifiedChinese];

  static Locale fromCode(String code) =>
      code == 'zh_CN' ? simplifiedChinese : english;

  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': enUs,
        'zh_CN': zhCn,
      };
}
