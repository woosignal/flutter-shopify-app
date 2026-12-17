import 'package:flutter/material.dart';
import 'package:nylo_framework/nylo_framework.dart';

class ProductQuantity extends StatefulWidget {
  const ProductQuantity({super.key, required this.productId});

  final int productId;

  static String state = "product_quantity";

  @override
  createState() => _ProductQuantityState();
}

class _ProductQuantityState extends NyState<ProductQuantity> {
  int quantity = 1;

  _ProductQuantityState() {
    stateName = ProductQuantity.state;
  }

  @override
  Map<String, Function> get stateActions => {
        "set_quantity": (data) {
          if (widget.productId != data['product_id']) return;
          setState(() {
            quantity = data['quantity'];
          });
        },
      };

  @override
  Widget view(BuildContext context) {
    return Text(
      quantity.toString(),
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }
}
