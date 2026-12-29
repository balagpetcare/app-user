import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import '../data/shop_api.dart';
import '../models/shop_models.dart';
import '../widgets/shop_ui.dart';

/// Opens the provider's page inside the app and never in a browser. The result of the page is not
/// trusted: the server asks the gateway itself and only its answer changes the order.
class ShopPaymentScreen {
  const ShopPaymentScreen._();

  static const MethodChannel _channel = MethodChannel('pranidoctor/payment');

  static Future<ShopPaymentResult> open(
    BuildContext context, {
    required ShopPaymentStarted started,
    required ShopText text,
  }) async {
    final url = Uri.tryParse(started.redirectUrl ?? '');
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      return const ShopPaymentResult.closed();
    }
    try {
      await _channel.invokeMethod<String>('checkout', {
        'url': url.toString(),
        'apiOrigin': 'https://${url.host}',
        'title': text('পেমেন্ট', 'Payment'),
        'allowedHosts':
            const String.fromEnvironment('EPS_CHECKOUT_ALLOWED_HOSTS')
                .split(',')
                .map((host) => host.trim().toLowerCase())
                .where((host) => host.isNotEmpty)
                .toList(),
      });
    } catch (_) {
      return const ShopPaymentResult.failed();
    }
    return const ShopPaymentResult.opened();
  }
}

/// What happened to the payment window. `opened` only means the page was shown; the order's own
/// payment status is still the truth.
enum ShopPaymentOutcome { opened, closed, failed }

class ShopPaymentResult {
  const ShopPaymentResult.opened() : outcome = ShopPaymentOutcome.opened;
  const ShopPaymentResult.closed() : outcome = ShopPaymentOutcome.closed;
  const ShopPaymentResult.failed() : outcome = ShopPaymentOutcome.failed;

  final ShopPaymentOutcome outcome;

  bool get opened => outcome == ShopPaymentOutcome.opened;
}

/// Asks the server to confirm one attempt and reads the payment status back. A `PENDING` answer is
/// not a failure: the provider has not decided yet, so the order screen keeps the pay button.
Future<String> verifyShopPayment(
  ShopSource source,
  ShopOrderDetail order,
) async {
  final payment = order.pendingPayment;
  if (payment == null) return order.paymentStatus;
  return source.verifyPayment(order.id, payment.merchantTransactionId);
}
