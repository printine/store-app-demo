import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_client.dart';
import '../../data/models/product_detail.dart';
import '../../data/models/product_summary.dart';
import '../../theme/app_colors.dart';
import '../information/information_view.dart';
import '../shell/shell_controller.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_filters.dart';
import 'product_gallery.dart';

class ProductContent extends StatelessWidget {
  const ProductContent({super.key, required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final packages = product.measuredPackageRows;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Section(
        title: 'product.details'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (product.descriptionHtml?.isNotEmpty ?? false)
            _DescriptionHtml(html: product.descriptionHtml!)
          else if (product.description.isNotEmpty)
            Text(product.description,
                style: TextStyle(fontSize: 14.sp, height: 1.7, color: AppColors.ink)),
          _Facts(product: product),
          if (product.attributes.isNotEmpty) ...[
            SizedBox(height: 8.h),
            for (final fact in product.attributes)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 10.h),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fact.label,
                      style: TextStyle(fontSize: 12.sp, color: AppColors.mutedText)),
                  SizedBox(height: 4.h),
                  Text(fact.value, style: TextStyle(fontSize: 15.sp, height: 1.4)),
                ]),
              ),
          ],
        ]),
      ),
      _Section(
        title: 'product.shipping'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('product.shippingDestination'.tr,
              style: TextStyle(fontSize: 14.sp, height: 1.7, color: AppColors.ink)),
          SizedBox(height: 8.h),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('product.shippingLead'.tr,
                style: TextStyle(fontSize: 14.sp, height: 1.7, color: AppColors.ink)),
            _PolicyLink(label: 'product.shoppingPolicy'.tr, page: 'shopping'),
            Text('product.shippingMid'.tr,
                style: TextStyle(fontSize: 14.sp, height: 1.7, color: AppColors.ink)),
            _PolicyLink(label: 'product.returnsPolicy'.tr, page: 'returns'),
            Text('product.shippingEnd'.tr,
                style: TextStyle(fontSize: 14.sp, height: 1.7, color: AppColors.ink)),
          ]),
        ]),
      ),
      if (packages.isNotEmpty)
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 8.h),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              product.packageRowsAreModelReference
                  ? 'product.modelSizeTitle'.tr
                  : 'product.sizeTitle'.tr,
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w500, height: 1.3),
            ),
            SizedBox(height: 6.h),
            Text(
              product.packageRowsAreModelReference
                  ? 'product.modelSizeBody'.tr
                  : 'product.sizeBody'.tr,
              style: TextStyle(fontSize: 13.sp, height: 1.5, color: AppColors.mutedText),
            ),
            SizedBox(height: 12.h),
            _PackageTable(rows: packages, model: product.packageRowsAreModelReference),
          ]),
        ),
    ]);
  }
}

class _PolicyLink extends StatelessWidget {
  const _PolicyLink({required this.label, required this.page});
  final String label, page;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => openUiPage(page),
        child: Text(label,
            style: TextStyle(
              fontSize: 14.sp,
              height: 1.7,
              color: AppColors.sageText,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
            )),
      );
}

class _DescriptionHtml extends StatelessWidget {
  const _DescriptionHtml({required this.html});
  final String html;

  @override
  Widget build(BuildContext context) {
    final origin = Get.isRegistered<ApiClient>() ? Get.find<ApiClient>().apiOrigin : null;
    return HtmlWidget(
      html,
      baseUrl: origin,
      buildAsync: false,
      textStyle: TextStyle(fontSize: 14.sp, height: 1.7, color: const Color(0xFF514D46)),
      onTapUrl: (url) async {
        final uri = origin?.resolve(url) ?? Uri.tryParse(url);
        if (uri == null) return true;
        if (uri.scheme == 'mailto' && uri.path.isNotEmpty) {
          try { await launchUrl(uri); } catch (_) {}
          return true;
        }
        await openProductLink(uri.toString());
        return true;
      },
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final source = switch (product.sourceKind) {
      'manual' => 'product.source.manual'.tr,
      'model' => 'product.source.model'.tr,
      'design_product' => 'product.source.design'.tr,
      _ => product.sourceKind,
    };
    final type = switch (product.mode) {
      ProductMode.fullCustom => 'product.type.full'.tr,
      ProductMode.easyCustomize => 'product.type.easy'.tr,
      ProductMode.readyToBuy => 'product.type.ready'.tr,
      ProductMode.standard => 'product.type.standard'.tr,
      ProductMode.catalog => 'product.type.catalog'.tr,
    };
    return Padding(
      padding: EdgeInsets.only(top: product.hasDescription ? 16.h : 0),
      child: Column(children: [
        if (source.isNotEmpty) _Fact('product.source'.tr, Text(source, textAlign: TextAlign.end, style: _valueStyle)),
        if (product.categories.isNotEmpty)
          _Fact('product.categories'.tr, _labels(product.categories, category: true)),
        if (product.collections.isNotEmpty)
          _Fact('product.collections'.tr, _labels(product.collections, category: false)),
        if (product.tags.isNotEmpty)
          _Fact('product.tags'.tr, Text(product.tags.join(', '), textAlign: TextAlign.end, style: _valueStyle)),
        if (product.productionTime != null)
          _Fact('product.productionTime'.tr, Text(product.productionTime!, textAlign: TextAlign.end, style: _valueStyle)),
        if (product.designerName != null)
          _Fact('product.designer'.tr, Text(product.designerName!, textAlign: TextAlign.end, style: _valueStyle)),
        _Fact('product.type'.tr, Text(type, textAlign: TextAlign.end, style: _valueStyle)),
      ]),
    );
  }

  Widget _labels(List<ProductLabel> items, {required bool category}) => Wrap(
        alignment: WrapAlignment.end,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) Text(', ', style: _valueStyle),
            _CatalogLink(label: items[index], category: category),
          ],
        ],
      );
}

TextStyle get _valueStyle => TextStyle(fontSize: 13.sp, height: 1.4, color: AppColors.mutedText);

class _CatalogLink extends StatelessWidget {
  const _CatalogLink({required this.label, required this.category});
  final ProductLabel label;
  final bool category;

  @override
  Widget build(BuildContext context) {
    final id = label.id;
    final linked = id != null && Get.isRegistered<ShopController>() && Get.isRegistered<ShellController>();
    return GestureDetector(
      onTap: linked
          ? () {
              Get.find<ShopController>().applyFilters(ShopFilters(
                categoryId: category ? id : null,
                collectionId: category ? null : id,
              ));
              Get.find<ShellController>().selectTab(ShellController.shopTab);
              Get.until((route) => route.isFirst);
            }
          : null,
      child: Text(label.name,
          style: _valueStyle.copyWith(
            decoration: linked ? TextDecoration.underline : null,
          )),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFE0D9CD))),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600)),
          SizedBox(width: 16.w),
          Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
        ]),
      );
}

class _PackageTable extends StatelessWidget {
  const _PackageTable({required this.rows, required this.model});
  final List<ProductPackageRow> rows;
  final bool model;

  @override
  Widget build(BuildContext context) {
    final header = TextStyle(
      fontSize: 11.sp,
      letterSpacing: 0.4,
      color: AppColors.mutedText,
      fontWeight: FontWeight.w600,
    );
    final cell = TextStyle(fontSize: 13.sp, color: AppColors.ink);
    String measure(String key, String unit, ProductPackageRow row) {
      final value = row.size[key];
      if (value == null) return '—';
      final shown = value == value.roundToDouble() ? '${value.toInt()}' : '$value';
      return '$shown $unit';
    }

    Widget box(String value, TextStyle style) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          child: Text(value, style: style),
        );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE2DCD1)),
          color: AppColors.paper,
        ),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: const TableBorder(horizontalInside: BorderSide(color: Color(0xFFEBE5DA))),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFF2EDE4)),
              children: [
                for (final value in [
                  model ? 'product.column.configuration'.tr : 'product.column.variant'.tr,
                  'product.column.length'.tr,
                  'product.column.width'.tr,
                  'product.column.height'.tr,
                  'product.column.weight'.tr,
                  'product.column.volume'.tr,
                ])
                  box(value, header),
              ],
            ),
            for (final row in rows)
              TableRow(children: [
                box(row.title, cell),
                box(measure('lengthCm', 'cm', row), cell),
                box(measure('widthCm', 'cm', row), cell),
                box(measure('heightCm', 'cm', row), cell),
                box(measure('weightGrams', 'g', row), cell),
                box(measure('volumeCm3', 'cm³', row), cell),
              ]),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatefulWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool _open = true;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Container(
              padding: EdgeInsets.symmetric(vertical: 14.h),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(children: [
                Expanded(child: Text(widget.title, style: TextStyle(fontSize: 16.sp))),
                Text(_open ? '−' : '+',
                    style: TextStyle(fontSize: 18.sp, color: const Color(0xFFA49A89))),
              ]),
            ),
          ),
          if (_open) Padding(padding: EdgeInsets.only(bottom: 16.h), child: widget.child),
        ]),
      );
}
