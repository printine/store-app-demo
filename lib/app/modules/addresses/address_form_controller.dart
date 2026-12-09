import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/address.dart';
import '../../data/models/shipping.dart';
import '../../data/repositories/address_repository.dart';
import '../../data/repositories/shipping_repository.dart';

class AddressFormController extends GetxController {
  AddressFormController(this._addressRepository, this._shippingRepository);

  final AddressRepository _addressRepository;
  final ShippingRepository _shippingRepository;

  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final phone = TextEditingController();
  final address1 = TextEditingController();
  final address2 = TextEditingController();
  final city = TextEditingController();
  final state = TextEditingController();
  final postal = TextEditingController();

  final RxList<ShippingCountry> countries = <ShippingCountry>[].obs;
  final Rxn<String> countryCode = Rxn<String>();
  final RxBool isDefault = false.obs;

  /// Only covers loading the address being edited. The form is shown as soon as
  /// that is available; the country list loads alongside it.
  final RxBool isLoading = true.obs;
  final RxBool isSaving = false.obs;

  /// Failure to load the address being edited, which blocks the form.
  final Rxn<ApiException> error = Rxn<ApiException>();

  /// Failure to load the country list. The form stays usable; only the country
  /// picker is unavailable until a retry succeeds.
  final Rxn<ApiException> countriesError = Rxn<ApiException>();
  final RxBool isCountriesLoading = false.obs;

  String? _addressId;
  Address? _existing;

  bool get isEditing => _addressId != null && _addressId!.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    _addressId = Get.parameters['addressId'];
    _load();
  }

  Future<void> reload() => _load();

  /// Retries just the country list, leaving the typed form contents alone.
  Future<void> reloadCountries() => _loadCountries(selectDefault: false);

  Future<void> _load() async {
    error.value = null;
    isLoading.value = isEditing;

    // Sequence matters only when editing: the fields need the saved address.
    // For a new address there is nothing to await, so the form appears at once
    // and the country list arrives in the background.
    if (isEditing) await _loadExisting();

    unawaited(_loadCountries(selectDefault: !isEditing));
  }

  Future<void> _loadExisting() async {
    try {
      final all = await _addressRepository.fetchAll();
      for (final address in all) {
        if (address.id == _addressId) {
          _existing = address;
          break;
        }
      }
      if (_existing == null) {
        throw const ApiException(ApiFailureKind.notFound);
      }
      _fill(_existing!);
    } on ApiException catch (failure) {
      error.value = failure;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadCountries({required bool selectDefault}) async {
    if (isCountriesLoading.value) return;
    isCountriesLoading.value = true;
    countriesError.value = null;
    try {
      final result = await _shippingRepository.fetchCountries();
      countries.assignAll(result);
      // Only fill in a starting country when the user has not chosen one.
      if (selectDefault && countryCode.value == null && result.isNotEmpty) {
        countryCode.value = _defaultCountry(result);
      }
    } on ApiException catch (failure) {
      countriesError.value = failure;
    } catch (_) {
      countriesError.value = const ApiException(ApiFailureKind.unknown);
    } finally {
      isCountriesLoading.value = false;
    }
  }

  void _fill(Address address) {
    firstName.text = address.firstName;
    lastName.text = address.lastName;
    phone.text = address.phone;
    address1.text = address.address1;
    address2.text = address.address2;
    city.text = address.city;
    state.text = address.state;
    postal.text = address.postal;
    isDefault.value = address.isDefault;
    countryCode.value = address.country;
  }

  Address? buildAddress() {
    final code = countryCode.value;
    if (code == null || code.isEmpty) return null;
    final address = Address(
      id: _existing?.id ?? '',
      firstName: firstName.text.trim(),
      lastName: lastName.text.trim(),
      phone: phone.text.trim(),
      country: code,
      address1: address1.text.trim(),
      address2: address2.text.trim(),
      city: city.text.trim(),
      state: state.text.trim(),
      postal: postal.text.trim(),
      isDefault: isDefault.value,
    );
    return address.isComplete ? address : null;
  }

  Future<bool> save() async {
    final address = buildAddress();
    if (address == null) {
      error.value = const ApiException(ApiFailureKind.badResponse);
      return false;
    }
    isSaving.value = true;
    error.value = null;
    try {
      if (isEditing) {
        await _addressRepository.update(
          _addressId!,
          address,
          isDefault: isDefault.value,
        );
      } else {
        await _addressRepository.create(
          address,
          isDefault: isDefault.value,
        );
      }
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  @override
  void onClose() {
    firstName.dispose();
    lastName.dispose();
    phone.dispose();
    address1.dispose();
    address2.dispose();
    city.dispose();
    state.dispose();
    postal.dispose();
    super.onClose();
  }

  String _defaultCountry(List<ShippingCountry> values) {
    for (final country in values) {
      if (country.code == 'US') return country.code;
    }
    return values.first.code;
  }
}
