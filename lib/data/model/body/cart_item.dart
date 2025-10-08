import 'package:get/get_rx/src/rx_types/rx_types.dart';

class CartItem {
  int id;
  int quantity;
  RxBool isSelected = true.obs;
  CartItem(
      {required this.id, required this.quantity, required bool? isSelected}) {
    this.isSelected.value = isSelected ?? true;
  }

  Map<String, dynamic> toJson() =>
      {'product_id': id, 'quantity': quantity, 'isSelected': isSelected.value};

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        id: json['product_id'],
        quantity: json['quantity'],
        isSelected: json['isSelected'] ?? true,
      );
}
