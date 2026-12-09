import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import 'easy_font_picker.dart';

/// Native controls following the storefront's area groups and configured cards.
class EasyCustomizationPanel extends StatelessWidget {
  const EasyCustomizationPanel(
      {super.key,
      required this.fields,
      required this.inputs,
      required this.areaNames,
      required this.onPatch,
      required this.onPickImage,
      this.loadFont,
      this.disabled = false,
      this.uploadingField});
  final List<Map<String, dynamic>> fields;
  final Map<String, TextEditingController> inputs;
  final Map<String, String> areaNames;
  final void Function(String id, Map<String, dynamic> changes) onPatch;
  final ValueChanged<String> onPickImage;
  final EasyFontLoader? loadFont;
  final bool disabled;
  final String? uploadingField;
  static const line = Color(0xFFE3DFD5);
  static const surface = Color(0xFFFAF8F4);

  InputDecoration _decoration({String? hint}) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      counterText: '',
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.r),
          borderSide: const BorderSide(color: line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.r),
          borderSide: const BorderSide(color: line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8.r),
          borderSide: const BorderSide(color: AppColors.coral, width: 1.5)));

  Widget _badge(String text) => Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
          color: const Color(0xFFE9EDDE),
          borderRadius: BorderRadius.circular(20.r)),
      child: Text(text,
          style: TextStyle(
              fontSize: 10.sp,
              color: const Color(0xFF40513A),
              fontWeight: FontWeight.w500)));

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final field in fields) {
      groups.putIfAbsent(field['area'] as String? ?? '', () => []).add(field);
    }
    // Match easyFieldGroups in the storefront: reverse areas, photo fields first.
    final areas = groups.keys.toList().reversed;
    int order(Map<String, dynamic> field) => field['type'] != 'image'
        ? 2
        : (field['choices'] as List? ?? []).isEmpty
            ? 0
            : 1;
    for (final group in groups.values) {
      group.sort((a, b) => order(a).compareTo(order(b)));
    }
    return Padding(
        padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 20.h),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                Text(ui('Personalize this design', '定制这款设计'),
                    style: TextStyle(
                        fontSize: 17.sp, fontWeight: FontWeight.w600)),
                _badge(ui('Easy Customize', '轻松定制')),
              ]),
          SizedBox(height: 14.h),
          Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                  color: const Color(0xFFF8F5ED),
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(12.r)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                        alignment: Alignment.centerLeft,
                        child: _badge(ui('Free Personalization', '免费个性定制'))),
                    for (final area in areas) ...[
                      SizedBox(height: 18.h),
                      Text(areaNames[area] ?? ui('Your design', '你的设计'),
                          style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF5B6347))),
                      SizedBox(height: 8.h),
                      Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: line),
                              borderRadius: BorderRadius.circular(8.r)),
                          child: Column(children: [
                            for (var i = 0; i < groups[area]!.length; i++) ...[
                              if (i > 0) SizedBox(height: 12.h),
                              _field(context, groups[area]![i]),
                            ],
                          ])),
                    ],
                    if (fields.isEmpty)
                      Padding(
                          padding: EdgeInsets.only(top: 18.h),
                          child: Text(
                              ui('No editable options are configured for this design.',
                                  '此模板没有可编辑选项。'),
                              style: TextStyle(
                                  fontSize: 13.sp,
                                  color: AppColors.mutedText))),
                  ])),
        ]));
  }

  Widget _field(BuildContext context, Map<String, dynamic> field) {
    final id = field['id'] as String, label = field['label'] as String;
    final input = inputs[id]!;
    final choices = (field['choices'] as List? ?? []).whereType<Map>().toList();
    final fonts = (field['fonts'] as List? ?? []).whereType<Map>().toList();
    final isText = field['type'] == 'text';
    final image = field['value'] as String? ?? '';
    return Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
            color: surface,
            border: Border.all(color: line),
            borderRadius: BorderRadius.circular(8.r)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 13.sp, fontWeight: FontWeight.w600))),
            if ((field['description'] as String? ?? '').isNotEmpty)
              Tooltip(
                  message: field['description'],
                  triggerMode: TooltipTriggerMode.tap,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6.w),
                      child: Icon(Icons.info_outline,
                          size: 16.w, color: AppColors.mutedText))),
            if (isText && field['showCount'] == true)
              ValueListenableBuilder<TextEditingValue>(
                  valueListenable: input,
                  builder: (_, value, __) => Text(
                      '${value.text.length}/${field['maxLength']}',
                      style: TextStyle(
                          fontSize: 11.sp, color: AppColors.mutedText))),
          ]),
          SizedBox(height: 10.h),
          if (isText && choices.isEmpty)
            Semantics(
                label: label,
                child: TextField(
                    controller: input,
                    enabled: !disabled,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    minLines: 2,
                    maxLines: 4,
                    maxLength: field['maxLength'] as int? ?? 500,
                    style: TextStyle(
                        fontSize: 15.sp, height: 1.4, color: AppColors.ink),
                    decoration: _decoration(hint: field['hint'] as String?),
                    onChanged: (value) => onPatch(id, {'text': value})))
          else if (isText)
            DropdownButtonFormField<String>(
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(8.r),
                value: choices.any((row) => row['value'] == input.text)
                    ? input.text
                    : null,
                isExpanded: true,
                decoration: _decoration(),
                style: TextStyle(fontSize: 14.sp, color: AppColors.ink),
                items: choices
                    .map((row) => DropdownMenuItem<String>(
                        value: row['value'],
                        child: Text('${row['label']}',
                            overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: disabled
                    ? null
                    : (value) {
                        if (value == null) return;
                        input.text = value;
                        onPatch(id, {'text': value});
                      })
          else if (choices.isNotEmpty)
            Wrap(spacing: 8.w, runSpacing: 8.h, children: [
              for (final choice in choices)
                Semantics(
                    button: true,
                    selected: image == choice['value'],
                    label: '${choice['label']}',
                    child: InkWell(
                        onTap: disabled
                            ? null
                            : () => onPatch(id, {'imageUrl': choice['value']}),
                        child: Container(
                            width: 64.w,
                            height: 64.w,
                            padding: EdgeInsets.all(4.w),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                    color: image == choice['value']
                                        ? AppColors.coral
                                        : line,
                                    width: image == choice['value'] ? 2 : 1),
                                borderRadius: BorderRadius.circular(8.r)),
                            child: _image(
                                '${choice['thumbnailUrl'] ?? choice['value']}')))),
            ])
          else
            Row(children: [
              SizedBox(width: 56.w, height: 56.w, child: _image(image)),
              const Spacer(),
              FilledButton(
                  onPressed: disabled ? null : () => onPickImage(id),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ink,
                      foregroundColor: Colors.white,
                      minimumSize: Size(76.w, 38.h),
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r))),
                  child: uploadingField == id
                      ? SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: const CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(ui('Replace', '替换'),
                          style: TextStyle(fontSize: 12.sp))),
            ]),
          if (fonts.isNotEmpty || field['color'] == true) ...[
            SizedBox(height: 12.h),
            Row(children: [
              if (fonts.isNotEmpty)
                Expanded(
                    child: EasyFontSelector(
                        fonts: fonts,
                        field: field,
                        disabled: disabled,
                        loadFont: loadFont,
                        onSelected: (index) => onPatch(id, {'font': index}))),
              if (field['color'] == true) ...[
                if (fonts.isNotEmpty) SizedBox(width: 10.w),
                Semantics(
                    button: true,
                    label: ui('$label: color', '$label：颜色'),
                    child: InkWell(
                        onTap: disabled
                            ? null
                            : () async {
                                final value = await _pickColor(
                                    context, '${field['fill'] ?? '#000000'}');
                                if (value != null)
                                  onPatch(id, {'color': value});
                              },
                        customBorder: const CircleBorder(),
                        child: Container(
                            width: 34.w,
                            height: 34.w,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(colors: [
                                  Colors.red,
                                  Colors.yellow,
                                  Colors.green,
                                  Colors.cyan,
                                  Colors.blue,
                                  Colors.purple,
                                  Colors.red
                                ])),
                            child: Icon(Icons.colorize_outlined,
                                size: 18.w, color: Colors.white)))),
              ],
            ]),
          ],
        ]));
  }

  Widget _image(String url) => ClipRRect(
      borderRadius: BorderRadius.circular(5.r),
      child: url.isEmpty
          ? const Icon(Icons.image_outlined, color: AppColors.mutedText)
          : Image.network(url,
              excludeFromSemantics: true,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined,
                  color: AppColors.mutedText)));

  Future<String?> _pickColor(BuildContext context, String initial) async {
    return showDialog<String>(
        context: context,
        builder: (context) => _ColorDialog(
            initial: RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(initial)
                ? initial.substring(1)
                : '000000',
            builder: (context, input) => AlertDialog(
                    backgroundColor: Colors.white,
                    title: Text(ui('Text color', '文字颜色')),
                    content: SizedBox(
                        width: 260.w,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Wrap(spacing: 12.w, runSpacing: 12.h, children: [
                            for (final color in [
                              '#000000',
                              '#FFFFFF',
                              '#D5664B',
                              '#6B7D64',
                              '#375B82',
                              '#C49B55',
                              '#E6ACB4',
                              '#9681B3'
                            ])
                              Semantics(
                                  button: true,
                                  label: color,
                                  child: InkWell(
                                      onTap: () =>
                                          Navigator.pop(context, color),
                                      customBorder: const CircleBorder(),
                                      child: Container(
                                          width: 40.w,
                                          height: 40.w,
                                          decoration: BoxDecoration(
                                              color: Color(int.parse(
                                                  'FF${color.substring(1)}',
                                                  radix: 16)),
                                              shape: BoxShape.circle,
                                              border:
                                                  Border.all(color: line))))),
                          ]),
                          SizedBox(height: 22.h),
                          TextField(
                              controller: input,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp('[a-fA-F0-9]'))
                              ],
                              decoration: _decoration().copyWith(
                                  labelText: ui('Hex color', '十六进制颜色'),
                                  prefixText: '#')),
                        ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(ui('Cancel', '取消'))),
                      ValueListenableBuilder<TextEditingValue>(
                          valueListenable: input,
                          builder: (_, value, __) => TextButton(
                              onPressed: value.text.length == 6
                                  ? () => Navigator.pop(
                                      context, '#${value.text.toUpperCase()}')
                                  : null,
                              child: Text(ui('Apply', '应用')))),
                    ])));
  }
}

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.initial, required this.builder});
  final String initial;
  final Widget Function(BuildContext, TextEditingController) builder;
  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late final _input = TextEditingController(text: widget.initial);
  @override
  Widget build(BuildContext context) => widget.builder(context, _input);
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }
}
