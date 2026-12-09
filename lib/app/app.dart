import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'bootstrap.dart';
import 'bindings/initial_binding.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'shared/widgets/foundation/app_notice.dart';
import 'theme/app_theme.dart';
import 'theme/app_typography.dart';
import 'translations/app_translations.dart';

class PrintineApp extends StatelessWidget {
  const PrintineApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    // GetMaterialApp registers translations only in initState. Keep its runtime
    // registry current when rebuilding after a translation edit / hot reload.
    Get.addTranslations(AppTranslations().keys);
    // The custom AppTopBar does not install Material AppBar's overlay style.
    // Keep it in the layer tree so route changes restore the default as well.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemUiOverlayStyle,
      child: ScreenUtilInit(
        designSize: const Size(390, 824),
        splitScreenMode: true,
        minTextAdapt: true,
        useInheritedMediaQuery: true,
        fontSizeResolver: AppTypography.fontSizeResolver,
        builder: (context, child) {
          return Obx(
            () => GetMaterialApp(
              title: 'Printine',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              builder: AppNotice.init(),
              translations: AppTranslations(),
              locale: dependencies.settings.locale.value,
              fallbackLocale: AppTranslations.english,
              supportedLocales: AppTranslations.supportedLocales,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              initialBinding: InitialBinding(dependencies),
              initialRoute: AppRoutes.main,
              getPages: AppPages.pages,
              unknownRoute: AppPages.notFoundPage,
            ),
          );
        },
      ),
    );
  }
}
