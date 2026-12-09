import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../shared/widgets/commerce/bag_shortcut.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../theme/app_colors.dart';
import '../account/account_view.dart';
import '../bag/bag_view.dart';
import '../home/home_view.dart';
import '../shop/shop_view.dart';
import 'shell_controller.dart';
import 'widgets/shell_bottom_nav.dart';

class ShellView extends GetView<ShellController> {
  const ShellView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final index = controller.currentTab.value;
      final count = controller.bagCount.value;
      return PopScope<Object?>(
        canPop: index == ShellController.homeTab,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) controller.goHome();
        },
        child: Scaffold(
          key: const Key('shell-view'),
          backgroundColor: AppColors.paper,
          appBar: AppTopBar(
            key: const ValueKey('topbar'),
            showLogo: true,
            actions: [
              BagShortcut(
                count: count,
                onPressed: () => controller.selectTab(ShellController.bagTab),
              ),
              SizedBox(width: 2.w),
            ],
          ),
          body: IndexedStack(
            index: index,
            children: const [
              HomeView(),
              ShopView(),
              BagView(),
              AccountView(),
            ],
          ),
          bottomNavigationBar: ShellBottomNav(
            currentIndex: index,
            bagCount: count,
            onSelect: controller.selectTab,
          ),
        ),
      );
    });
  }
}
