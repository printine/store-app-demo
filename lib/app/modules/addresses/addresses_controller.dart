import 'package:get/get.dart';

import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/address.dart';
import '../../data/repositories/address_repository.dart';

class AddressesController extends GetxController {
  AddressesController(this._repository);

  final AddressRepository _repository;

  final Rx<LoadPhase> phase = LoadPhase.loading.obs;
  final RxList<Address> addresses = <Address>[].obs;
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxBool isMutating = false.obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    phase.value = LoadPhase.loading;
    error.value = null;
    try {
      final result = await _repository.fetchAll();
      addresses.assignAll(result);
      phase.value = result.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } on ApiException catch (failure) {
      error.value = failure;
      phase.value = LoadPhase.error;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      phase.value = LoadPhase.error;
    }
  }

  Future<bool> makeDefault(Address address) async {
    isMutating.value = true;
    error.value = null;
    try {
      await _repository.update(address.id, address, isDefault: true);
      await load();
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isMutating.value = false;
    }
  }

  Future<bool> delete(Address address) async {
    isMutating.value = true;
    error.value = null;
    try {
      await _repository.delete(address.id);
      await load();
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isMutating.value = false;
    }
  }
}
