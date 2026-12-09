import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/models/product_summary.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_image.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../information/information_view.dart';

/// Presentation state only. A design is never added to the cart until the
/// existing customization contract can produce a saved draft and preview.
class DesignUiState extends GetxController {
  ProductSummary? product;
  final words = TextEditingController(text: '');
  final tool = 'text'.obs;
  final front = true.obs;
  final color = AppColors.oat.obs;
  final selected = 0.obs;
  final imagePath = RxnString();
  @override
  void onClose() {
    words.dispose();
    super.onClose();
  }
}

DesignUiState designUi() {
  if (!Get.isRegistered<DesignUiState>())
    Get.put(DesignUiState(), permanent: true);
  return Get.find<DesignUiState>();
}

class DesignView extends StatelessWidget {
  const DesignView({super.key, required this.page});
  final String page;
  @override
  Widget build(BuildContext context) {
    final state = designUi();
    if (Get.arguments is ProductSummary)
      state.product = Get.arguments as ProductSummary;
    final title = {
      'designs': ui('Your designs', '保存的设计'),
      'designDetail': ui('Saved design', '设计详情'),
      'editor': ui('Your canvas', '全定制编辑器'),
      'library': ui('Your library', '图片与素材'),
      'editorPreview': ui('Design preview', '编辑器预览')
    }[page]!;
    final button = switch (page) {
      'editor' => ui('Preview & save', '预览并保存'),
      'library' => ui('Use selected artwork', '使用所选图案'),
      'editorPreview' => ui('Save design & add to bag', '保存设计并加入购物车'),
      _ => null
    };
    return AppPage(
        topBar: AppTopBar(
            title: title,
            showBack: true,
            actions: page == 'editor'
                ? [
                    TextButton(
                        onPressed: () => openUiPage('editorPreview'),
                        child: Text(ui('Preview', '预览'),
                            style: TextStyle(fontSize: 13.sp)))
                  ]
                : const []),
        bottomAction: button == null
            ? null
            : AppButton(
                label: button,
                expand: true,
                onPressed: page == 'editorPreview'
                    ? null
                    : () => openUiPage(
                        page == 'editor' ? 'editorPreview' : 'editor')),
        child: page == 'editor'
            ? _editor(context, state)
            : ListView(
                padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
                children: switch (page) {
                  'designs' => _designs(context, state),
                  'designDetail' => _detail(context, state),
                  'library' => _library(context, state),
                  _ => _preview(context, state)
                }));
  }

  Widget _visual(DesignUiState state, double height) => Obx(() => Container(
      height: height.w,
      width: double.infinity,
      decoration: BoxDecoration(
          color: state.color.value, borderRadius: BorderRadius.circular(7.r)),
      child: state.imagePath.value != null
          ? Image.file(File(state.imagePath.value!), fit: BoxFit.contain)
          : state.product != null
              ? AppImage(
                  url: state.product!.imageUrl,
                  semanticLabel: state.product!.title,
                  fit: BoxFit.contain)
              : Center(
                  child: AppIcon(AppAssets.iconBag,
                      size: 40.w, color: AppColors.mutedText))));
  List<Widget> _designs(BuildContext context, DesignUiState state) => [
        AppFlowHeading(
            eyebrow: 'LITTLE IDEAS, SAFELY KEPT',
            title: ui('Your creative corner.', '你的小小创意角落。'),
            message: ui(
                'Pick up where your imagination left off.', '接着上一次的灵感，继续创造。')),
        // There is no saved-draft index endpoint in the current interface. Do not
        // substitute the prototype's two hardcoded drafts for a customer's data.
        AppButton(
            label: ui('Find another canvas', '寻找下一件好物'),
            expand: true,
            onPressed: () => openUiPage('shop')),
      ];
  List<Widget> _detail(BuildContext context, DesignUiState state) => [
        AppFlowHeading(
            eyebrow: 'A PERSONAL ORIGINAL',
            title: ui('An idea worth keeping.', '值得收藏的一个灵感。')),
        _visual(state, 265),
        if (state.product != null)
          Padding(
              padding: EdgeInsets.only(top: 23.h, bottom: 12.h),
              child: Text(state.product!.title,
                  style: Theme.of(context).textTheme.titleMedium)),
        _kv(context, ui('Your words', '你的文字'), state.words.text),
        _kv(context, ui('Version', '版本'), '—'),
        AppButton(
            label: ui('Keep editing', '继续编辑'),
            expand: true,
            onPressed: () => openUiPage('editor')),
        SizedBox(height: 10.h),
        AppButton(
            label: ui('Use on another specification', '用于其他规格'),
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => openUiPage('shop')),
      ];
  Widget _editor(BuildContext context, DesignUiState state) => Obx(() =>
      ListView(padding: EdgeInsets.zero, children: [
        Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Row(children: [
              for (final item in [
                ('text', 'T', ui('Text', '文字')),
                ('image', '▧', ui('Images', '图片')),
                ('shape', '✳', ui('Shapes', '图形')),
                ('color', '◒', ui('Color', '颜色')),
                ('layers', '▱', ui('Layers', '图层'))
              ])
                Expanded(
                    child: TextButton(
                        onPressed: () => state.tool.value = item.$1,
                        child: Column(children: [
                          Text(item.$2,
                              style: TextStyle(
                                  fontSize: 18.sp,
                                  color: state.tool.value == item.$1
                                      ? AppColors.ink
                                      : AppColors.mutedText)),
                          Text(item.$3,
                              style: TextStyle(
                                  fontSize: 12.sp, color: AppColors.mutedText))
                        ])))
            ])),
        Container(
            color: const Color(0xFFF0EDE6),
            padding: EdgeInsets.all(20.w),
            child: _visual(state, 290)),
        Padding(
            padding: EdgeInsets.all(20.w),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(ui('Your canvas', '你的画布'),
                        style: Theme.of(context).textTheme.titleMedium)),
                Text(ui('Front view', '正面视图'),
                    style: Theme.of(context).textTheme.bodySmall)
              ]),
              SizedBox(height: 16.h),
              Text(ui('Your words', '你的文字'), style: TextStyle(fontSize: 14.sp)),
              SizedBox(height: 7.h),
              TextField(
                  controller: state.words,
                  style: TextStyle(fontSize: 16.sp),
                  decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(5.r),
                          borderSide:
                              const BorderSide(color: AppColors.border)))),
              SizedBox(height: 12.h),
              Wrap(spacing: 7.w, children: [
                for (final label in [
                  ui('Classic', '经典衬线'),
                  ui('Modern', '简约现代')
                ])
                  OutlinedButton(
                      onPressed: () {},
                      child: Text(label, style: TextStyle(fontSize: 14.sp)))
              ]),
              SizedBox(height: 14.h),
              Text(ui('Canvas color', '包身颜色'),
                  style: TextStyle(fontSize: 13.sp)),
              SizedBox(height: 8.h),
              Row(children: [
                for (final color in [
                  AppColors.oat,
                  AppColors.sage,
                  AppColors.ink
                ])
                  Padding(
                      padding: EdgeInsets.only(right: 9.w),
                      child: InkWell(
                          onTap: () => state.color.value = color,
                          child: Container(
                              width: 26.w,
                              height: 26.w,
                              decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: state.color.value == color
                                          ? AppColors.ink
                                          : AppColors.border,
                                      width: state.color.value == color
                                          ? 2
                                          : 1)))))
              ]),
              UiV1Row(
                  title: ui('Choose artwork', '选择图片与素材'),
                  onTap: () => openUiPage('library')),
            ])),
      ]));
  List<Widget> _library(BuildContext context, DesignUiState state) => [
        AppFlowHeading(
            eyebrow: 'A LITTLE INSPIRATION',
            title: ui('Your kind of artwork.', '选择你的灵感素材。')),
        Row(children: [
          Text(ui('Your images', '我的图片'),
              style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          UiV1Link(
              label: ui('Upload guidance', '上传说明'),
              onTap: () => AppNotice.info(ui(
                  'JPEG · PNG · WebP\nUp to 10 MiB per image.',
                  'JPEG · PNG · WebP\n单图最大 10 MiB。')))
        ]),
        Obx(() => Wrap(spacing: 10.w, runSpacing: 10.h, children: [
              for (var i = 0; i < 6; i++)
                InkWell(
                    onTap: () => state.selected.value = i,
                    child: Container(
                        width: 100.w,
                        height: 100.w,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: [
                              AppColors.oat,
                              AppColors.sage,
                              AppColors.peach,
                              AppColors.lavender,
                              AppColors.softBackdrop,
                              AppColors.butter
                            ][i],
                            borderRadius: BorderRadius.circular(7.r),
                            border: Border.all(
                                color: state.selected.value == i
                                    ? AppColors.ink
                                    : Colors.transparent)),
                        child: Text(['✳', '☀', '♡', '◒', '◇', '✿'][i],
                            style: TextStyle(
                                fontSize: 34.sp, color: AppColors.mutedText))))
            ])),
        SizedBox(height: 16.h),
        AppButton(
            label: ui('Choose image', '选择图片'),
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () async {
              final picked =
                  await ImagePicker().pickImage(source: ImageSource.gallery);
              if (picked != null) {
                final size = await picked.length();
                if (size <= 10 * 1024 * 1024)
                  state.imagePath.value = picked.path;
                else
                  AppNotice.error(ui(
                      'The image is too large. Choose an image up to 10 MiB.',
                      '图片过大，请选择不超过 10 MiB 的图片。'));
              }
            }),
        UiV1Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('JPEG · PNG · WebP',
              style: Theme.of(context).textTheme.titleMedium),
          Text(ui('Up to 10 MiB per image.', '单图最大 10 MiB。'),
              style: Theme.of(context).textTheme.bodySmall)
        ])),
      ];
  List<Widget> _preview(BuildContext context, DesignUiState state) => [
        AppFlowHeading(
            eyebrow: 'ONE LAST LOOK',
            title: ui('Look what you made.', '看看你的创作。')),
        _visual(state, 330),
        Row(children: [
          Text(ui('Front view', '正面视图'),
              style: Theme.of(context).textTheme.bodySmall),
          const Spacer(),
          UiV1Link(
              label: ui('Back to edit', '返回编辑'),
              onTap: () => openUiPage('editor'))
        ]),
        UiV1Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ui('Your latest design', '你的最新设计'),
              style: Theme.of(context).textTheme.titleMedium),
          Text(state.words.text, style: Theme.of(context).textTheme.bodySmall)
        ])),
        Text('product.customizationUnavailable'.tr,
            style: Theme.of(context).textTheme.bodySmall),
      ];
  Widget _kv(BuildContext context, String title, String value) => Padding(
      padding: EdgeInsets.symmetric(vertical: 7.h),
      child: Row(children: [
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.bodySmall)),
        Text(value, style: Theme.of(context).textTheme.bodySmall)
      ]));
}
