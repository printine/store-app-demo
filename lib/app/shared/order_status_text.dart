import 'package:get/get.dart';

String localizeOrderStatus(String status) {
  switch (status.trim().toLowerCase()) {
    case 'order confirmed':
      return 'orders.status.orderConfirmed'.tr;
    case 'in production':
      return 'orders.status.inProduction'.tr;
    case 'preparing shipment':
      return 'orders.status.preparingShipment'.tr;
    case 'partially shipped':
      return 'orders.status.partiallyShipped'.tr;
    case 'shipped':
      return 'orders.status.shipped'.tr;
    case 'delivered':
      return 'orders.status.delivered'.tr;
    case 'needs attention':
      return 'orders.status.needsAttention'.tr;
    case 'cancelled':
      return 'orders.status.cancelled'.tr;
    default:
      return status;
  }
}
