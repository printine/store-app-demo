import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/services/app_settings_service.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../theme/app_colors.dart';

class LanguageView extends StatefulWidget {
  const LanguageView({super.key});

  @override
  State<LanguageView> createState() => _LanguageViewState();
}

class _LanguageViewState extends State<LanguageView> {
  bool _persistFailed = false;

  Future<void> _selectLanguage(String code) async {
    final saved = await Get.find<AppSettingsService>().setLocaleCode(code);
    if (!mounted) return;
    setState(() {
      _persistFailed = !saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<AppSettingsService>();
    return AppPage(
      topBar: AppTopBar(
        title: 'language.title'.tr,
        showBack: true,
      ),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
        children: [
          AppFlowHeading(
              eyebrow: 'language.eyebrow'.tr,
              title: 'language.heading'.tr,
              message: 'language.body'.tr),
          Obx(
            () => Column(
              children: [
                _LanguageOption(
                  key: const ValueKey('language-en'),
                  label: 'language.english'.tr,
                  description: 'language.englishDescription'.tr,
                  selected: settings.localeCode.value == 'en',
                  onTap: () => _selectLanguage('en'),
                ),
                SizedBox(height: 10.h),
                _LanguageOption(
                  key: const ValueKey('language-zh_CN'),
                  label: 'language.chinese'.tr,
                  description: 'language.chineseDescription'.tr,
                  selected: settings.localeCode.value == 'zh_CN',
                  onTap: () => _selectLanguage('zh_CN'),
                ),
              ],
            ),
          ),
          if (_persistFailed) ...[
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppColors.errorBackground,
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(
                  color: AppColors.coral.withOpacity(0.35),
                ),
              ),
              child: Text(
                'language.persistFailed'.tr,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    super.key,
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'language.selectSemantics'.trParams({'language': label}),
      child: Material(
        color: selected ? const Color(0xFFF9F6EF) : AppColors.paper,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7.r),
          side: BorderSide(
            color: selected ? const Color(0xFF74674F) : AppColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 15.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 12.w,
                    color: const Color(0xFF74674F)),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                            fontSize: 16.sp, fontWeight: FontWeight.w500),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        description,
                        style: TextStyle(
                            fontSize: 13.sp, color: const Color(0xFF96846A)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
