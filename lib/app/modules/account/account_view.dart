import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/services/session_service.dart';
import '../../data/repositories/address_repository.dart';
import '../../data/repositories/order_repository.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_refresh_view.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../information/information_view.dart';
import '../shell/shell_controller.dart';

class AccountView extends StatefulWidget {
  const AccountView({super.key});
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  int? orders, addresses;
  Worker? worker;
  String? _countsOwner;
  int _countsGeneration = 0;
  Future<IndicatorResult>? _countsInFlight;
  @override
  void initState() {
    super.initState();
    worker = ever(Get.find<SessionService>().customer, (_) => _loadCounts());
    _loadCounts();
  }

  Future<IndicatorResult> _loadCounts() {
    final session = Get.find<SessionService>();
    final id = session.customer.value?.id;
    if (id == _countsOwner && _countsInFlight != null) return _countsInFlight!;
    final generation = ++_countsGeneration;
    if (_countsOwner != id) {
      _countsOwner = id;
      if (mounted)
        setState(() {
          orders = null;
          addresses = null;
        });
    }
    if (id == null) {
      _countsInFlight = null;
      return Future.value(IndicatorResult.success);
    }
    bool current() =>
        mounted &&
        generation == _countsGeneration &&
        session.customer.value?.id == id;
    final future = () async {
      var failed = false;
      await Future.wait([
        Get.find<OrderRepository>().fetchAccountOrders().then((value) {
          if (current()) setState(() => orders = value.length);
        }).catchError((_) {
          failed = true;
        }),
        Get.find<AddressRepository>().fetchAll().then((value) {
          if (current()) setState(() => addresses = value.length);
        }).catchError((_) {
          failed = true;
        }),
      ]);
      return failed || !current()
          ? IndicatorResult.fail
          : IndicatorResult.success;
    }();
    _countsInFlight = future;
    return future.whenComplete(() {
      if (identical(_countsInFlight, future)) _countsInFlight = null;
    });
  }

  @override
  void dispose() {
    worker?.dispose();
    super.dispose();
  }

  String count(int? n) => n == null ? '—' : n.toString().padLeft(2, '0');
  void shop() {
    Get.find<ShellController>().selectTab(ShellController.shopTab);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        if (!Get.find<SessionService>().isAuthenticated) {
          return _content(context, const ClampingScrollPhysics());
        }
        return AppRefreshView(
          key: const ValueKey('account-refresh'),
          onRefresh: _loadCounts,
          builder: (context, physics) => _content(context, physics),
        );
      });

  Widget _content(BuildContext context, ScrollPhysics physics) => Obx(() {
        final session = Get.find<SessionService>();
        final customer = session.customer.value;
        if (customer == null && session.isRestoring.value) {
          return SingleChildScrollView(
              physics: physics,
              key: const ValueKey('account-restoring'),
              child: const AppLoadingState());
        }
        if (customer == null && session.lastError.value != null) {
          return SingleChildScrollView(
              physics: physics,
              key: const ValueKey('account-restore-error'),
              child: AppErrorState(
                title: 'error.title'.tr,
                error: session.lastError.value,
                onRetry: session.restore,
              ));
        }
        if (customer == null)
          return ListView(
              key: const PageStorageKey('account-scroll'),
              physics: physics,
              padding: EdgeInsets.zero,
              children: [
                Container(
                    color: const Color(0xFFF3EEE3),
                    padding:
                        EdgeInsets.symmetric(horizontal: 22.w, vertical: 26.h),
                    margin: EdgeInsets.only(bottom: 20.h),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('YOUR LITTLE CREATIVE CORNER',
                              style: Theme.of(context).textTheme.labelSmall),
                          SizedBox(height: 7.h),
                          Text('you.guestTitle'.tr, style: uiSerif(29)),
                          SizedBox(height: 7.h),
                          Text('you.guestBody'.tr,
                              style: TextStyle(
                                  fontSize: 14.sp,
                                  color: const Color(0xFF9D8B6D),
                                  height: 1.6)),
                          SizedBox(height: 18.h),
                          AppButton(
                              label: 'common.signIn'.tr,
                              expand: true,
                              onPressed: () => Get.toNamed(AppRoutes.login)),
                        ])),
                Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Column(children: [
                      UiV1Row(
                          titleFontSize: 15,
                          key: const ValueKey('you-orders'),
                          title: 'orders.findGuest'.tr,
                          icon: AppAssets.iconBox,
                          onTap: () => Get.toNamed(AppRoutes.orderLookup)),
                      UiV1Row(
                          titleFontSize: 15,
                          title: ui('Help & information', '帮助与信息'),
                          icon: AppAssets.iconHelp,
                          onTap: () => openUiPage('help')),
                      UiV1Row(
                          titleFontSize: 15,
                          title: ui('About Printine', '关于 Printine'),
                          onTap: () => openUiPage('about')),
                    ])),
              ]);
        final name =
            customer.firstName.isEmpty ? customer.email : customer.firstName;
        return ListView(
            key: const PageStorageKey('account-scroll'),
            physics: physics,
            padding: EdgeInsets.only(bottom: 20.h),
            children: [
              Container(
                  color: const Color(0xFFF4F0E8),
                  padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 24.h),
                  child: Column(children: [
                    Row(children: [
                      Container(
                          width: 56.w,
                          height: 56.w,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: const Color(0xFFDED3BE),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: const Color(0x88FFFFFF), width: 3)),
                          child: Text(name.characters.first.toUpperCase(),
                              style: uiSerif(26,
                                  italic: true,
                                  color: const Color(0xFF827057)))),
                      SizedBox(width: 14.w),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('you.eyebrow'.tr,
                                style: TextStyle(
                                    fontSize: 11.sp,
                                    letterSpacing: 1.2,
                                    color: const Color(0xFF9E8A6B))),
                            SizedBox(height: 5.h),
                            Text('you.welcome'.trParams({'name': name}),
                                style: uiSerif(28, height: 1.1)
                                    .copyWith(letterSpacing: -.7)),
                            SizedBox(height: 5.h),
                            Text(customer.email,
                                style: TextStyle(
                                    fontSize: 13.sp,
                                    color: const Color(0xFF9D8F77)))
                          ]))
                    ]),
                    SizedBox(height: 23.h),
                    Row(children: [
                      _stat(count(orders), ui('Orders', '订单'),
                          () => Get.toNamed(AppRoutes.orders),
                          valueKey: const ValueKey('account-orders-count')),
                      _stat('—', ui('Designs', '设计'),
                          () => openUiPage('designs')),
                      _stat(count(addresses), ui('Addresses', '地址'),
                          () => Get.toNamed(AppRoutes.addresses),
                          valueKey: const ValueKey('account-addresses-count'),
                          last: true)
                    ]),
                  ])),
              _section('you.account'.tr, [
                UiV1Row(
                    titleFontSize: 15,
                    key: const ValueKey('you-orders'),
                    title: 'you.orders'.tr,
                    icon: AppAssets.iconBox,
                    onTap: () => Get.toNamed(AppRoutes.orders)),
                UiV1Row(
                    titleFontSize: 15,
                    title: 'you.designs'.tr,
                    extra: '—',
                    icon: AppAssets.iconBag,
                    onTap: () => openUiPage('designs')),
                UiV1Row(
                    titleFontSize: 15,
                    key: const ValueKey('you-addresses'),
                    title: 'you.addresses'.tr,
                    icon: AppAssets.iconPin,
                    onTap: () async {
                      await Get.toNamed(AppRoutes.addresses);
                      _loadCounts();
                    }),
                UiV1Row(
                    titleFontSize: 15,
                    key: const ValueKey('you-settings'),
                    title: 'you.settings'.tr,
                    icon: AppAssets.iconUser,
                    onTap: () => Get.toNamed(AppRoutes.settings)),
              ]),
              _section('you.preferences'.tr, [
                UiV1Row(
                    titleFontSize: 15,
                    title: ui('Track an order', '查询订单'),
                    icon: AppAssets.iconBox,
                    onTap: () => Get.toNamed(AppRoutes.orderLookup)),
                UiV1Row(
                    titleFontSize: 15,
                    title: ui('Help & information', '帮助与信息'),
                    icon: AppAssets.iconHelp,
                    onTap: () => openUiPage('help')),
              ]),
              Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 8.h),
                  child: Material(
                      color: const Color(0xFFE4E9DD),
                      borderRadius: BorderRadius.circular(7.r),
                      child: InkWell(
                          onTap: shop,
                          child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 16.w, vertical: 18.h),
                              child: Row(children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(
                                          ui('Your next idea starts here.',
                                              '下一个灵感，从这里开始。'),
                                          style: uiSerif(23, italic: true)),
                                      SizedBox(height: 4.h),
                                      Text(
                                          ui('Find something to make your own.',
                                              '寻找一件可以加入你心意的好物。'),
                                          style: TextStyle(
                                              fontSize: 12.sp,
                                              color: const Color(0xFF859173)))
                                    ])),
                                AppIcon(AppAssets.iconUpRight, size: 24.w)
                              ]))))),
              SizedBox(height: 23.h),
              Text('you.footer'.tr,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11.sp,
                      letterSpacing: 1.4,
                      color: const Color(0xFFB0A38E))),
            ]);
      });
  Widget _section(String title, List<Widget> children) => Padding(
      padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 5.h),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                fontSize: 12.sp,
                letterSpacing: 1,
                color: const Color(0xFF9B8F7B))),
        SizedBox(height: 10.h),
        ...children
      ]));
  Widget _stat(String value, String label, VoidCallback onTap,
          {bool last = false, Key? valueKey}) =>
      Expanded(
          child: InkWell(
              onTap: onTap,
              child: Container(
                  decoration: BoxDecoration(
                      border: last
                          ? null
                          : const Border(
                              right: BorderSide(color: Color(0xFFDFD7C8)))),
                  child: Column(children: [
                    Text(value, key: valueKey, style: uiSerif(22)),
                    SizedBox(height: 3.h),
                    Text(label,
                        style: TextStyle(
                            fontSize: 12.sp, color: const Color(0xFF98876E)))
                  ]))));
}
