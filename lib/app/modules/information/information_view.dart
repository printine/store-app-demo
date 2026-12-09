import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../shell/shell_controller.dart';
import '../../shared/widgets/foundation/ui_v1_state.dart';
import 'reference_states.dart';
import '../designs/design_views.dart';
import '../product/product_information_view.dart';

class UiV1Reference {
  static final presentation = Future.wait([manifest, content]);
  static final Future<Map<String, dynamic>> manifest = rootBundle
      .loadString('assets/ui_v1/reference.json')
      .then((s) => (jsonDecode(s) as Map).cast<String, dynamic>());
  static final Future<Map<String, dynamic>> content = rootBundle
      .loadString('assets/ui_v1/content.json')
      .then((s) => (jsonDecode(s) as Map).cast<String, dynamic>());
}

void openUiPage(String id) {
  final route = switch (id) {
    'login' => AppRoutes.login,
    'register' => AppRoutes.register,
    'forgot' => AppRoutes.forgotPassword,
    'settings' => AppRoutes.settings,
    'profile' => AppRoutes.profile,
    'password' => AppRoutes.password,
    'language' => AppRoutes.language,
    'addresses' => AppRoutes.addresses,
    'addressNew' => AppRoutes.addressNew,
    'orderDetail' ||
    'tracking' ||
    'claim' ||
    'orderSaved' =>
      AppRoutes.orderLookup,
    'detail' => AppRoutes.main,
    'orders' => AppRoutes.orders,
    'lookup' => AppRoutes.orderLookup,
    'checkoutContact' ||
    'checkoutAddress' ||
    'checkoutDelivery' ||
    'checkoutReview' =>
      AppRoutes.checkout,
    _ => AppRoutes.info(id),
  };
  if (['home', 'shop', 'cart', 'account'].contains(id)) {
    final shell = Get.find<ShellController>();
    final tab = ['home', 'shop', 'cart', 'account'].indexOf(id);
    if (Get.key.currentState?.canPop() ?? false) Get.until((r) => r.isFirst);
    shell.selectTab(tab);
  } else {
    Get.toNamed(route);
  }
}

class InformationView extends StatelessWidget {
  const InformationView({super.key});
  @override
  Widget build(BuildContext context) {
    final id = Get.parameters['page'] ?? 'help';
    if (['designs', 'designDetail', 'editor', 'library', 'editorPreview']
        .contains(id)) return DesignView(page: id);
    if (['productInfo', 'productSize'].contains(id))
      return ProductInformationView(page: id);
    final state = referenceStates[id];
    if (state != null)
      return AppPage(
          topBar: AppTopBar(title: state[1], showBack: true),
          child: SingleChildScrollView(
              child: UiV1State(
                  symbol: state[0],
                  title: state[1],
                  message: state[2],
                  eyebrow:
                      id == 'notFound' ? '404 · PRINTINE' : 'A LITTLE MOMENT',
                  actionLabel: state[4],
                  action: () => openUiPage(state[3]),
                  onHelp: () => openUiPage('help'))));
    return FutureBuilder<List<Map<String, dynamic>>>(
        future: UiV1Reference.presentation,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final page = data == null
              ? null
              : (data[0]['pages'] as List)
                  .cast<Map>()
                  .firstWhereOrNull((p) => p['id'] == id);
          final node = data?[1][uiChinese ? 'zh' : 'en']?[id];
          final title = node == null
              ? ui('Page not found', '页面不存在')
              : page?[uiChinese ? 'zh' : 'en'] as String? ?? 'Printine';
          return AppPage(
              topBar: AppTopBar(title: title, showBack: true),
              child: node == null
                  ? data == null
                      ? const Center(child: CircularProgressIndicator())
                      : UiV1State(
                          symbol: 'help',
                          title: referenceStates['notFound']![1],
                          message: referenceStates['notFound']![2],
                          eyebrow: '404 · PRINTINE',
                          actionLabel: referenceStates['notFound']![4],
                          action: () => openUiPage('shop'),
                          onHelp: () => openUiPage('help'))
                  : SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
                      child: _ContentNode(node: node, page: id)));
        });
  }
}

class _ContentNode extends StatelessWidget {
  const _ContentNode({required this.node, required this.page});
  final dynamic node;
  final String page;
  static String text(dynamic n) {
    if (n is String) return n;
    if (n['tag'] == 'br') return '\n';
    return (n['children'] as List).map(text).join();
  }

  @override
  Widget build(BuildContext context) {
    if (node is String)
      return Text(node, style: Theme.of(context).textTheme.bodyMedium);
    final n = node as Map;
    final tag = n['tag'];
    final attrs = n['attrs'] as Map;
    final children = n['children'] as List;
    final cls = attrs['class'] ?? '';
    Widget column([List? nodes]) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: (nodes ?? children)
            .map((c) => _ContentNode(node: c, page: page))
            .toList());
    if (tag == 'artwork')
      return SvgPicture.asset(
          'assets/ui_v1/${page == 'story' ? 'mug' : 'tote'}.svg',
          fit: BoxFit.contain);
    if (tag == 'svg') return const SizedBox.shrink();
    if (cls == 'sub-eyebrow')
      return Text(text(n), style: Theme.of(context).textTheme.labelSmall);
    if (tag == 'h1')
      return Padding(
          padding: EdgeInsets.only(top: 8.h, bottom: 10.h),
          child:
              Text(text(n), style: Theme.of(context).textTheme.headlineMedium));
    if (tag == 'h2')
      return Padding(
          padding: EdgeInsets.only(top: 23.h, bottom: 12.h),
          child: Text(text(n), style: Theme.of(context).textTheme.titleMedium));
    if (tag == 'h3')
      return Padding(
          padding: EdgeInsets.only(top: 12.h, bottom: 7.h),
          child: Text(text(n),
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)));
    if (tag == 'p')
      return Padding(
          padding: EdgeInsets.only(bottom: cls == 'lede' ? 22.h : 12.h),
          child: Text(text(n),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontSize: cls == 'page-notice' ? 13.sp : 16.sp)));
    if (tag == 'strong')
      return Text(text(n),
          style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.ink));
    if (cls == 'policy-meta')
      return Padding(
          padding: EdgeInsets.only(bottom: 18.h),
          child: Text(text(n),
              style: TextStyle(fontSize: 13.sp, color: AppColors.mutedText)));
    if (cls == 'soft-panel' || cls == 'hero-note')
      return UiV1Panel(child: column());
    if (cls == 'visual-tile') {
      final height = double.tryParse(RegExp(r'height:(\d+)px')
                  .firstMatch(attrs['style'] ?? '')
                  ?.group(1) ??
              '230') ??
          230;
      return Container(
          height: height.w,
          width: double.infinity,
          margin: EdgeInsets.only(bottom: 12.h),
          decoration: BoxDecoration(
              color: page == 'story'
                  ? const Color(0xFFE2E8D9)
                  : const Color(0xFFEEE5D7),
              borderRadius: BorderRadius.circular(7.r)),
          child: SvgPicture.asset(
              'assets/ui_v1/${page == "story" ? "mug" : "tote"}.svg',
              fit: BoxFit.contain));
    }
    if (tag == 'blockquote')
      return Container(
          margin: EdgeInsets.symmetric(vertical: 22.h),
          padding: EdgeInsets.only(left: 15.w),
          decoration: const BoxDecoration(
              border:
                  Border(left: BorderSide(color: Color(0xFFCBB797), width: 2))),
          child: Text(text(n), style: uiSerif(23, height: 1.4, italic: true)));
    if (tag == 'details') {
      final summary =
          children.whereType<Map>().firstWhere((c) => c['tag'] == 'summary');
      return _FaqItem(
          title: text(summary),
          body: children.where((c) => c != summary).map(text).join('\n'),
          initiallyExpanded: attrs.containsKey('open'));
    }
    if (tag == 'button') {
      final destination = attrs['data-destination'] ?? attrs['data-page'];
      final action = destination == null ? null : () => openUiPage(destination);
      if (cls == 'info-row-button') {
        final main = children.whereType<Map>().toList().firstWhereOrNull(
            (c) => (c['attrs'] as Map)['class'] == 'row-main');
        final small = (main?['children'] as List? ?? [])
            .whereType<Map>()
            .toList()
            .firstWhereOrNull((c) => c['tag'] == 'small');
        String title = main == null
            ? text(n)
            : (main['children'] as List)
                .where((c) => c != small)
                .map(text)
                .join();
        final raw = jsonEncode(children);
        final icon =
            RegExp(r'#i-([a-z-]+)').firstMatch(raw)?.group(1) ?? 'arrow';
        return UiV1Row(
            title: title,
            subtitle: small == null ? null : text(small),
            icon: 'assets/svg/icons/$icon.svg',
            onTap: action);
      }
      if (cls == 'quiet-link' || cls == 'continue-button')
        return UiV1Link(
            label: text(n), onTap: action, center: cls == 'continue-button');
      return Padding(
          padding: EdgeInsets.only(top: cls == 'dark-button' ? 18.h : 10.h),
          child: AppButton(
              label: text(n),
              onPressed: action,
              expand: true,
              variant: cls == 'dark-button'
                  ? AppButtonVariant.primary
                  : AppButtonVariant.secondary));
    }
    return column();
  }
}

class _FaqItem extends StatefulWidget {
  const _FaqItem(
      {required this.title,
      required this.body,
      required this.initiallyExpanded});
  final String title, body;
  final bool initiallyExpanded;
  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  late bool expanded = widget.initiallyExpanded;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(vertical: 13.h),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE8E0D2)))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
              button: true,
              expanded: expanded,
              child: InkWell(
                onTap: () => setState(() => expanded = !expanded),
                child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 6.h),
                    child: Row(children: [
                      Expanded(
                          child: Text(widget.title,
                              style: TextStyle(
                                  fontSize: 16.sp, color: AppColors.ink))),
                      SizedBox(width: 12.w),
                      Text(expanded ? '−' : '+',
                          style: TextStyle(
                              fontSize: 17.sp, color: const Color(0xFFA29378))),
                    ])),
              )),
          if (expanded)
            Padding(
                padding: EdgeInsets.only(top: 5.h, bottom: 2.h),
                child: Text(widget.body,
                    style: TextStyle(
                        fontSize: 14.sp,
                        height: 1.6,
                        color: AppColors.mutedText))),
        ]),
      );
}
