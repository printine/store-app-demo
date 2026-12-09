import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/cart_service.dart';
import '../../core/services/checkout_payment_service.dart';
import '../../core/services/order_access_service.dart';
import '../../core/services/session_service.dart';
import '../../core/utils/ids.dart';
import '../../data/models/address.dart';
import '../../data/models/cart_line.dart';
import '../../data/models/shipping.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/address_repository.dart';
import '../../data/repositories/order_repository.dart';
import '../../data/repositories/shipping_repository.dart';

class CheckoutController extends GetxController {
  CheckoutController({
    required CartService cart,
    required SessionService session,
    required AddressRepository addressRepository,
    required ShippingRepository shippingRepository,
    required OrderRepository orderRepository,
    required OrderAccessService orderAccess,
    CheckoutPaymentService? payments,
  })  : _cart = cart,
        _session = session,
        _addressRepository = addressRepository,
        _shippingRepository = shippingRepository,
        _orderRepository = orderRepository,
        _orderAccess = orderAccess,
        payments = payments;

  final CartService _cart;
  final SessionService _session;
  final AddressRepository _addressRepository;
  final ShippingRepository _shippingRepository;
  final OrderRepository _orderRepository;
  final OrderAccessService _orderAccess;
  final CheckoutPaymentService? payments;

  final email = TextEditingController();
  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final phone = TextEditingController();
  final address1 = TextEditingController();
  final address2 = TextEditingController();
  final city = TextEditingController();
  final state = TextEditingController();
  final postal = TextEditingController();

  final RxList<ShippingCountry> countries = <ShippingCountry>[].obs;
  final RxnString countryCode = RxnString();
  final RxList<Address> addresses = <Address>[].obs;
  final RxnString selectedAddressId = RxnString();
  final RxBool useNewAddress = true.obs;
  final Rxn<ShippingQuotes> quotes = Rxn<ShippingQuotes>();
  final Rxn<ShippingOption> selectedQuote = Rxn<ShippingOption>();
  final RxBool isLoading = true.obs;
  final RxBool isQuoting = false.obs;
  final RxBool isSubmitting = false.obs;
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxString message = ''.obs;
  final Rxn<StoreOrder> createdOrder = Rxn<StoreOrder>();
  final RxnString createdAccessToken = RxnString();
  final RxnString pendingPaymentOrderNo = RxnString();
  final RxBool isSubmissionFrozen = false.obs;
  CheckoutRequest? _frozenRequest;
  ShippingOption? _frozenQuote;
  ShippingSelection? _frozenShipping;
  OrderCreated? _awaitingPayment;
  List<CartLine>? _frozenCart;
  String? _checkoutOwner;

  String _idempotencyKey = newIdempotencyKey();
  String _accessToken = newGuestAccessToken();
  String _paymentReturnState = uuidV4();

  bool get isSignedIn => _session.isAuthenticated;
  int? get cartSubtotalMinor => _cart.subtotalMinor;
  String get reviewEmail => _frozenRequest?.email ?? email.text.trim();
  Address? get reviewAddress => _frozenRequest?.address ?? effectiveAddress;
  List<CartLine> get reviewLines => _frozenCart ?? _cart.lines;
  String get reviewShippingName =>
      _frozenShipping?.name ?? selectedQuote.value?.name ?? '';
  int get reviewSubtotalMinor =>
      _frozenShipping?.subtotalMinor ??
      quotes.value?.subtotalMinor ??
      cartSubtotalMinor ??
      0;
  int? get reviewShippingMinor =>
      _frozenShipping?.shippingMinor ?? selectedQuote.value?.priceMinor;
  List<Address> get savedAddresses => addresses;

  Address? get selectedAddress {
    final id = selectedAddressId.value;
    if (id == null) return null;
    for (final address in addresses) {
      if (address.id == id) return address;
    }
    return null;
  }

  Address? get effectiveAddress {
    if (!useNewAddress.value) return selectedAddress;
    final code = countryCode.value;
    if (code == null) return null;
    final address = Address(
      id: '',
      firstName: firstName.text.trim(),
      lastName: lastName.text.trim(),
      phone: phone.text.trim(),
      country: code,
      address1: address1.text.trim(),
      address2: address2.text.trim(),
      city: city.text.trim(),
      state: state.text.trim(),
      postal: postal.text.trim(),
      isDefault: false,
    );
    return address.isComplete ? address : null;
  }

  @override
  void onInit() {
    super.onInit();
    final customer = _session.customer.value;
    email.text = customer?.email ?? '';
    firstName.text = customer?.firstName ?? '';
    lastName.text = customer?.lastName ?? '';
    phone.text = customer?.phone ?? '';
    unawaited(payments?.loadConfig() ?? Future<void>.value());
    _load();
  }

  Future<void> _load() async {
    isLoading.value = true;
    error.value = null;
    try {
      final countryResult = await _shippingRepository.fetchCountries();
      countries.assignAll(countryResult);
      if (countryResult.isNotEmpty) {
        countryCode.value = _defaultCountry(countryResult);
      }

      if (_session.isAuthenticated) {
        final addressResult = await _addressRepository.fetchAll();
        addresses.assignAll(addressResult);
        Address? defaultAddress;
        for (final address in addressResult) {
          if (address.isDefault) {
            defaultAddress = address;
            break;
          }
        }
        if (defaultAddress != null) {
          applyAddress(defaultAddress);
        } else if (addressResult.isNotEmpty) {
          selectedAddressId.value = addressResult.first.id;
          useNewAddress.value = false;
        }
      }
    } on ApiException catch (failure) {
      error.value = failure;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> reload() => _load();

  void applyAddress(Address address) {
    firstName.text = address.firstName;
    lastName.text = address.lastName;
    phone.text = address.phone;
    if (address.country.trim().isNotEmpty) {
      countryCode.value = address.country;
    }
    address1.text = address.address1;
    address2.text = address.address2;
    city.text = address.city;
    state.text = address.state;
    postal.text = address.postal;
    if (address.id.isNotEmpty) selectedAddressId.value = address.id;
    useNewAddress.value = true;
    _invalidateQuotes();
  }

  void chooseAddress(String id) {
    selectedAddressId.value = id;
    useNewAddress.value = false;
    _invalidateQuotes();
  }

  void chooseNewAddress() {
    useNewAddress.value = true;
    _invalidateQuotes();
  }

  void selectQuote(ShippingOption option) {
    selectedQuote.value = option;
    message.value = '';
  }

  void _invalidateQuotes() {
    quotes.value = null;
    selectedQuote.value = null;
  }

  Future<bool> requestQuotes() async {
    message.value = '';
    error.value = null;
    final address = effectiveAddress;
    if (address == null) {
      message.value = 'checkout.addressRequired'.tr;
      return false;
    }
    if (_cart.lines.isEmpty) {
      message.value = 'checkout.noItems'.tr;
      return false;
    }
    isQuoting.value = true;
    try {
      final result = await _shippingRepository.createQuotes(
        cart: _cart.lines,
        destination: address,
      );
      if (result.options.isEmpty) {
        _invalidateQuotes();
        message.value = 'checkout.quotesEmpty'.tr;
        return false;
      }
      quotes.value = result;
      selectedQuote.value = result.options.first;
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      _invalidateQuotes();
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      _invalidateQuotes();
      return false;
    } finally {
      isQuoting.value = false;
    }
  }

  Future<bool> placeOrder() async {
    if (isSubmitting.value) return false;
    message.value = '';
    error.value = null;
    if (_cart.hasPendingMerge) {
      message.value = 'bag.mergePending'.tr;
      return false;
    }
    final address = _frozenRequest?.address ?? effectiveAddress;
    final emailText = _frozenRequest?.email ?? email.text.trim();
    final quote = _frozenQuote ?? selectedQuote.value;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(emailText)) {
      message.value = 'checkout.emailRequired'.tr;
      return false;
    }
    if (address == null) {
      message.value = 'checkout.addressRequired'.tr;
      return false;
    }
    if (quote == null) {
      message.value = 'checkout.quoteRequired'.tr;
      return false;
    }
    isSubmitting.value = true;
    try {
      await payments?.ensureReady();
      if (payments?.hasPending == true) {
        pendingPaymentOrderNo.value = payments!.active.value!.orderNo;
        return true;
      }
      final owner = _session.customer.value?.id == null
          ? 'guest'
          : 'customer:${_session.customer.value!.id}';
      if (_checkoutOwner != null && _checkoutOwner != owner) {
        throw const ApiException(ApiFailureKind.cancelled);
      }
      if (_frozenRequest == null) {
        final lines = List<CartLine>.unmodifiable(_cart.lines);
        final shipping = await _shippingRepository.validate(
            quoteId: quote.quoteId, cart: lines, destination: address);
        if (owner !=
            (_session.customer.value?.id == null
                ? 'guest'
                : 'customer:${_session.customer.value!.id}')) {
          throw const ApiException(ApiFailureKind.cancelled);
        }
        _checkoutOwner = owner;
        _frozenCart = lines;
        _frozenQuote = quote;
        _frozenShipping = shipping;
        _frozenRequest = CheckoutRequest(
          cart: lines,
          quoteId: quote.quoteId,
          email: emailText,
          address: address,
          idempotencyKey: _idempotencyKey,
          accessToken: _accessToken,
          paymentReturnState: _paymentReturnState,
        );
        isSubmissionFrozen.value = true;
      }
      // After an unknown response, retry the original frozen request and key.
      final created = _awaitingPayment ??
          await _orderRepository.createOrder(_frozenRequest!);
      if (owner !=
          (_session.customer.value == null
              ? 'guest'
              : 'customer:${_session.customer.value!.id}')) {
        throw const ApiException(ApiFailureKind.cancelled);
      }
      if (created.order.paymentStatus == OrderPaymentStatus.pending) {
        _awaitingPayment = created;
        if (payments == null)
          throw const ApiException(ApiFailureKind.invalidResponse);
        await payments!.begin(created, _frozenCart!, owner);
        pendingPaymentOrderNo.value = created.order.orderNo;
        return true;
      }
      if (created.order.paymentStatus != OrderPaymentStatus.paid &&
          created.order.paymentStatus != OrderPaymentStatus.notRequired) {
        throw const ApiException(ApiFailureKind.conflict);
      }
      _orderAccess.remember(created.order.orderNo, created.accessToken);
      createdOrder.value = created.order;
      createdAccessToken.value = created.accessToken;
      // The server clears the account cart inside the order transaction. For a
      // guest cart, remove the local copy explicitly.
      if (_session.isAuthenticated) {
        await _cart.refreshAccount();
      } else {
        if (created.order.paymentStatus == OrderPaymentStatus.paid) {
          await _cart.completeGuestPayment(
              _idempotencyKey.substring(5), _frozenCart!);
        } else {
          await _cart.clear();
        }
      }
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      if (failure.kind == ApiFailureKind.conflict) {
        if (failure.restartCheckout) {
          _frozenRequest = null;
          _frozenQuote = null;
          _frozenShipping = null;
          isSubmissionFrozen.value = false;
          _frozenCart = null;
          _awaitingPayment = null;
          _checkoutOwner = null;
          _idempotencyKey = newIdempotencyKey();
          _accessToken = newGuestAccessToken();
          _paymentReturnState = uuidV4();
        }
        _invalidateQuotes();
        message.value = 'checkout.quotesChanged'.tr;
      }
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  String _defaultCountry(List<ShippingCountry> values) {
    for (final country in values) {
      if (country.code == 'US') return country.code;
    }
    return values.first.code;
  }

  @override
  void onClose() {
    email.dispose();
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
}
