import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../shared/app_assets.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_layout.dart';
import '../../../shared/widgets/commerce/bag_badge.dart';
import '../../../shared/widgets/foundation/app_icon.dart';

class ShellBottomNav extends StatelessWidget {
  const ShellBottomNav({
    super.key,
    required this.currentIndex,
    required this.bagCount,
    required this.onSelect,
  });

  final int currentIndex;
  final int bagCount;
  final ValueChanged<int> onSelect;

  static const _items = [
    (id: 'home', labelKey: 'nav.home', icon: AppAssets.iconHome),
    (id: 'shop', labelKey: 'nav.shop', icon: AppAssets.iconShop),
    (id: 'bag', labelKey: 'nav.bag', icon: AppAssets.iconBag),
    (id: 'you', labelKey: 'nav.you', icon: AppAssets.iconUser),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.paper,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < _items.length; index++)
                Expanded(
                  child: _NavItem(
                    key: ValueKey('shell-tab-${_items[index].id}'),
                    item: _items[index],
                    selected: currentIndex == index,
                    count: index == 2 ? bagCount : 0,
                    onTap: () => onSelect(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.item,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final ({String id, String labelKey, String icon}) item;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : AppColors.mutedText;
    return Semantics(
      selected: selected,
      button: true,
      label: item.labelKey.tr,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppLayout.touchHeight(52)),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AppIcon(item.icon, size: 21.w, color: color),
                    if (count > 0)
                      Positioned(
                        top: -6.h,
                        right: -14.w,
                        child: BagBadge(count: count),
                      ),
                  ],
                ),
                SizedBox(height: 3.h),
                Text(
                  item.labelKey.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 12.sp,
                        color: color,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        letterSpacing: 0.1,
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
