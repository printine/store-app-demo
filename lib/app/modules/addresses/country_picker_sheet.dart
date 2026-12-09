import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../data/models/shipping.dart';
import '../../theme/app_colors.dart';
import '../../theme/filter_sheet_theme.dart';

/// Bottom-sheet country picker for the address form.
///
/// Returns the chosen ISO 3166-1 alpha-2 code, or null when dismissed. Flags
/// come from `country_flags`, which draws them from the same code, so no
/// country-name matching is needed.
Future<String?> showCountryPicker(
  BuildContext context, {
  required List<ShippingCountry> countries,
  required String? selectedCode,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.paper,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
    ),
    builder: (_) => CountryPickerSheet(
      countries: countries,
      selectedCode: selectedCode,
    ),
  );
}

class CountryPickerSheet extends StatefulWidget {
  const CountryPickerSheet({
    super.key,
    required this.countries,
    required this.selectedCode,
  });

  final List<ShippingCountry> countries;
  final String? selectedCode;

  @override
  State<CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<CountryPickerSheet> {
  late final List<ShippingCountry> _sorted = [...widget.countries]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  late final ScrollController _scroll = ScrollController();

  /// Row height used to bring the current selection into view without needing
  /// to measure every item first.
  static const double _rowExtent = 60;

  @override
  void initState() {
    super.initState();
    // Open on the current selection rather than at "A", so re-opening the
    // picker does not lose the user's place in a long list.
    final index = _sorted.indexWhere((c) => c.code == widget.selectedCode);
    if (index > 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final target = (index * _rowExtent)
            .clamp(0.0, _scroll.position.maxScrollExtent);
        _scroll.jumpTo(target);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: FilterSheetTheme.light(),
      child: Builder(builder: _buildSheet),
    );
  }

  Widget _buildSheet(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        // Leaves the sheet scrollable but never taller than most of the screen.
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 32.w,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 6.h, 8.w, 6.h),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'addresses.country'.tr,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('country-picker-close'),
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 22),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                key: const ValueKey('country-picker-list'),
                controller: _scroll,
                shrinkWrap: true,
                padding: EdgeInsets.only(bottom: 12.h),
                itemCount: _sorted.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final country = _sorted[index];
                  final selected = country.code == widget.selectedCode;
                  return _CountryRow(
                    key: ValueKey('country-option-${country.code}'),
                    country: country,
                    selected: selected,
                    onTap: () => Navigator.of(context).pop(country.code),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryRow extends StatelessWidget {
  const _CountryRow({
    super.key,
    required this.country,
    required this.selected,
    required this.onTap,
  });

  final ShippingCountry country;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 14.h),
        child: Row(
          children: [
            CountryFlag.fromCountryCode(
              country.code,
              width: 28.w,
              height: 20.w,
              shape: const RoundedRectangle(3),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Text(
                country.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 16.sp,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                    ),
              ),
            ),
            if (selected)
              Icon(Icons.check, size: 20.w, color: AppColors.ink),
          ],
        ),
      ),
    );
  }
}
