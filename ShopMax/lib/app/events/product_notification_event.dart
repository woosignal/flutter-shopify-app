import 'package:firebase_messaging/firebase_messaging.dart';
import '/resources/pages/product_detail_page.dart';
import 'package:nylo_framework/nylo_framework.dart';

class ProductNotificationEvent implements NyEvent {
  @override
  final listeners = {
    _DefaultListener: _DefaultListener(),
  };
}

class _DefaultListener extends NyListener {
  @override
  handle(dynamic event) async {
    RemoteMessage message = event['RemoteMessage'];

    if (!message.data.containsKey('product_id')) {
      return;
    }

    // The payload is whatever the sender put in it, so it is validated as a
    // number and then passed as the String the page reads.
    int? productId = int.tryParse("${message.data['product_id']}");
    if (productId == null) {
      return;
    }

    routeTo(ProductDetailPage.path, data: productId.toString());
  }
}
