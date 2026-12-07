// Non-web builds (widget tests): there is no Razorpay Checkout script, so checkout never opens.
typedef CheckoutResult = ({String orderId, String paymentId, String signature});

Future<CheckoutResult?> openRazorpayCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String name,
  required String description,
  String? email,
  String? phone,
  String? method,
  String? image,
}) async =>
    null;
