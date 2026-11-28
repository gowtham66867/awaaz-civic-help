import 'dart:convert';
import 'dart:js_interop';

@JS('wellnessPaytmCheckout')
external void _checkout(JSString data);

void openStagingCheckout(Map<String, dynamic> checkout) {
  if (checkout['environment'] != 'staging') {
    throw StateError('Staging checkout only');
  }
  _checkout(jsonEncode(checkout).toJS);
}
