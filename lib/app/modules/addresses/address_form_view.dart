import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../data/models/shipping.dart';
import '../../core/network/api_exception.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'address_form_controller.dart';
import 'country_picker_sheet.dart';
import '../../data/repositories/address_repository.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class AddressFormView extends StatefulWidget {
  const AddressFormView({super.key});

  @override
  State<AddressFormView> createState() => _AddressFormViewState();
}

class _AddressFormViewState extends State<AddressFormView> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AddressFormController>();
    return AppPage(
      topBar: AppTopBar(
        title: controller.isEditing
            ? 'addresses.editTitle'.tr
            : 'addresses.newTitle'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => AppButton(
            label: 'addresses.save'.tr,
            expand: true,
            busy: controller.isSaving.value,
            onPressed: controller.isSaving.value
                ? null
                : () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    if (await controller.save()) {
                      Get.back(result: true);
                      AppNotice.success('addresses.saved'.tr);
                    }
                  },
          )),
      child: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: AppLoadingState());
        }
        final error = controller.error.value;
        if (error != null) {
          return AppErrorState(
            title: localizeApiFailure(error),
            error: error,
            onRetry: controller.reload,
          );
        }
        return Form(
          key: _formKey,
          child: ListView(
            cacheExtent: 10000,
            padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
            children: [
              AppFlowHeading(
                  eyebrow: 'addresses.formEyebrow'.tr,
                  title: controller.isEditing
                      ? 'addresses.editHeading'.tr
                      : 'addresses.newHeading'.tr),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: controller.firstName,
                      label: 'auth.firstName'.tr,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: requiredValidator,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: AppTextField(
                      controller: controller.lastName,
                      label: 'auth.lastName'.tr,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: requiredValidator,
                    ),
                  ),
                ],
              ),
              AppTextField(
                controller: controller.phone,
                label: 'addresses.phone'.tr,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
              ),
              _CountryField(
                countries: controller.countries,
                value: controller.countryCode.value,
                onChanged: (code) => controller.countryCode.value = code,
                label: 'addresses.country'.tr,
                requiredMessage: 'validation.required'.tr,
                loading: controller.isCountriesLoading.value,
                failure: controller.countriesError.value,
                onRetry: controller.reloadCountries,
              ),
              AppTextField(
                controller: controller.address1,
                label: 'addresses.address1'.tr,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                validator: requiredValidator,
              ),
              AppTextField(
                controller: controller.address2,
                label: 'addresses.address2'.tr,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
              ),
              AppTextField(
                controller: controller.city,
                label: 'addresses.city'.tr,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: requiredValidator,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: controller.state,
                      label: 'addresses.state'.tr,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: AppTextField(
                      controller: controller.postal,
                      label: 'addresses.postal'.tr,
                      textInputAction: TextInputAction.done,
                      validator: requiredValidator,
                    ),
                  ),
                ],
              ),
              _CompactCheckRow(
                key: const ValueKey('address-default-checkbox'),
                label: 'addresses.makeDefault'.tr,
                value: controller.isDefault.value,
                onChanged: (value) =>
                    controller.isDefault.value = value ?? false,
              ),
              if (controller.isEditing)
                UiV1Link(
                    label: ui('Delete this address', '删除此地址'),
                    center: true,
                    onTap: controller.isSaving.value
                        ? null
                        : () async {
                            final confirmed = await showUiV1Confirm(context,
                                title: 'addresses.deleteTitle'.tr,
                                message: 'addresses.deleteBody'.tr,
                                confirm: ui('Remove address', '确认删除'));
                            if (confirmed != true) return;
                            final id = Get.parameters['addressId'];
                            if (id == null) return;
                            controller.isSaving.value = true;
                            try {
                              await Get.find<AddressRepository>().delete(id);
                              Get.back(result: true);
                            } on ApiException catch (failure) {
                              AppNotice.error(localizeApiFailure(failure));
                            } catch (_) {
                              AppNotice.error('error.unknown'.tr);
                            } finally {
                              controller.isSaving.value = false;
                            }
                          }),
              SizedBox(height: 10.h),
              if (error != null)
                Padding(
                  padding: EdgeInsets.only(bottom: 12.h),
                  child: Text(
                    localizeApiFailure(error),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                        ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

/// Checkbox plus label on one compact line.
///
/// `CheckboxListTile` reserves a 40pt tap target and a fixed 56pt row height,
/// which leaves the small box floating far from its label. This draws a
/// 20pt box next to the text and keeps the tap target on the whole row.
class _CompactCheckRow extends StatelessWidget {
  const _CompactCheckRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool?> onChanged;

  static const double _boxSize = 20;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      label: label,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(4.r),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          child: Row(children: [
            SizedBox(
              width: _boxSize.w,
              height: _boxSize.w,
              child: Checkbox(
                value: value,
                onChanged: onChanged,
                activeColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFD9D1C2), width: 1.4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3.r)),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            SizedBox(width: 9.w),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 15.sp, color: AppColors.ink),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Country selector that opens the flag picker sheet.
///
/// Wrapped in a [FormField] so it participates in [Form.validate] like the
/// text fields around it, while the sheet itself handles the actual choice.
class _CountryField extends StatelessWidget {
  const _CountryField({
    required this.countries,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.requiredMessage,
    required this.loading,
    required this.failure,
    required this.onRetry,
  });

  final List<ShippingCountry> countries;
  final String? value;
  final ValueChanged<String> onChanged;
  final String label;
  final String requiredMessage;
  final bool loading;
  final Object? failure;
  final VoidCallback onRetry;

  String? _nameFor(String? code) {
    if (code == null) return null;
    for (final country in countries) {
      if (country.code == code) return country.name;
    }
    // A saved address can reference a country the destination list no longer
    // returns; show the code rather than an empty field.
    return code;
  }

  @override
  Widget build(BuildContext context) {
    // The field is interactive as soon as a country is chosen or the list has
    // arrived; until then it reports its own state instead of blocking the
    // whole form.
    final canPick = countries.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: FormField<String>(
        initialValue: value,
        validator: (_) =>
            value == null || value!.isEmpty ? requiredMessage : null,
        builder: (state) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
              ),
              SizedBox(height: 7.h),
              Semantics(
                button: canPick,
                label: label,
                child: InkWell(
                  key: const ValueKey('address-country-trigger'),
                  borderRadius: BorderRadius.circular(5.r),
                  onTap: canPick
                      ? () async {
                          final picked = await showCountryPicker(
                            context,
                            countries: countries,
                            selectedCode: value,
                          );
                          if (picked == null) return;
                          onChanged(picked);
                          state.didChange(picked);
                        }
                      : null,
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 11.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(5.r),
                      border: Border.all(
                          color: state.hasError
                              ? AppColors.error
                              : AppColors.border),
                    ),
                    child: Row(
                      children: [
                        if (value != null) ...[
                          CountryFlag.fromCountryCode(
                            value!,
                            width: 24.w,
                            height: 17.w,
                            shape: const RoundedRectangle(3),
                          ),
                          SizedBox(width: 10.w),
                        ],
                        Expanded(
                          child: Text(
                            _nameFor(value) ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                    fontSize: 16.sp, color: AppColors.ink),
                          ),
                        ),
                        if (loading)
                          SizedBox(
                              width: 16.w,
                              height: 16.w,
                              child: const CircularProgressIndicator(
                                  strokeWidth: 2))
                        else
                          Icon(Icons.keyboard_arrow_down,
                              size: 20.w, color: AppColors.ink),
                      ],
                    ),
                  ),
                ),
              ),
              if (failure != null && !loading)
                Padding(
                  padding: EdgeInsets.only(top: 6.h, left: 2.w),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                        'addresses.countriesUnavailable'.tr,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.error),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('address-country-retry'),
                      onPressed: onRetry,
                      style: TextButton.styleFrom(
                          minimumSize: const Size(44, 32),
                          padding: EdgeInsets.symmetric(horizontal: 8.w)),
                      child: Text('common.retry'.tr),
                    ),
                  ]),
                )
              else if (state.hasError)
                Padding(
                  padding: EdgeInsets.only(top: 6.h, left: 2.w),
                  child: Text(
                    state.errorText!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
