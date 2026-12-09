import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'app_button.dart';
import 'app_icon.dart';
import 'ui_v1_widgets.dart';

class UiV1State extends StatelessWidget {
  const UiV1State(
      {super.key,
      required this.symbol,
      required this.title,
      required this.message,
      this.eyebrow = 'A LITTLE MOMENT',
      this.action,
      this.actionLabel,
      this.onHelp});
  final String symbol, title, message, eyebrow;
  final VoidCallback? action, onHelp;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 80.w,
            height: 80.w,
            margin: EdgeInsets.only(top: 30.h, bottom: 20.h),
            decoration: const BoxDecoration(
                color: Color(0xFFEFE8DA), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon('assets/svg/icons/$symbol.svg',
                size: 30.w, color: const Color(0xFFAB9875))),
        Text(eyebrow,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall),
        SizedBox(height: 8.h),
        Text(title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
        SizedBox(height: 10.h),
        Text(message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium),
        SizedBox(height: 22.h),
        if (actionLabel != null)
          AppButton(label: actionLabel!, onPressed: action, expand: true),
        if (onHelp != null)
          UiV1Link(
              label: ui('Need a little help?', '需要帮助？'),
              center: true,
              onTap: onHelp),
      ]));
}
