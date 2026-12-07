import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Result of a successful Razorpay Checkout, sent to Spring to verify (P2-RBL-03, AC "PAID within 5 s").
typedef CheckoutResult = ({String orderId, String paymentId, String signature});

@JS('Razorpay')
extension type _Razorpay._(JSObject _) implements JSObject {
  external _Razorpay(JSObject options);
  external void open();
}

/// Opens Razorpay Checkout (UPI, card, net banking) for an order Spring created.
/// Completes with null if the resident closes it without paying.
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
}) {
  final done = Completer<CheckoutResult?>();
  JSObject obj(Map<String, Object?> m) {
    final o = JSObject();
    m.forEach((k, v) {
      if (v != null) o.setProperty(k.toJS, v is String ? v.toJS : v is int ? v.toJS : v as JSAny);
    });
    return o;
  }

  final options = obj({
    'key': keyId,
    'order_id': orderId,
    'amount': amountPaise,
    'currency': 'INR',
    'name': name,
    'description': description,
    'image': image,
    'prefill': obj({'email': email, 'contact': phone, 'method': method}),
    'theme': obj({'color': '#3D7BF7'}),
    'handler': ((JSObject r) {
      String s(String k) => (r.getProperty<JSString?>(k.toJS))?.toDart ?? '';
      if (!done.isCompleted) {
        done.complete((orderId: s('razorpay_order_id'), paymentId: s('razorpay_payment_id'), signature: s('razorpay_signature')));
      }
    }).toJS,
    'modal': obj({
      'ondismiss': (() {
        if (!done.isCompleted) done.complete(null);
      }).toJS,
    }),
  });
  _Razorpay(options).open();
  return done.future;
}
