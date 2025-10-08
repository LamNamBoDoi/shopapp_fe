import 'package:shopapp_v1/data/model/body/order_detail.dart';

class OrderResponse {
  int? id;
  String? fullName;
  String? email;
  String? phoneNumber;
  String? address;
  String? note;
  DateTime? orderDate;
  String? status;
  double? totalMoney;
  String? shippingMethod;
  String? shippingAddress;
  DateTime? shippingDate;
  String? trackingNumber;
  String? paymentMethod;
  bool? active;
  int? userId;
  List<OrderDetail>? orderDetails;

  OrderResponse({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.address,
    required this.note,
    required this.orderDate,
    required this.status,
    required this.totalMoney,
    required this.shippingMethod,
    required this.shippingAddress,
    required this.shippingDate,
    required this.trackingNumber,
    required this.paymentMethod,
    required this.active,
    required this.userId,
    required this.orderDetails,
  });

  factory OrderResponse.fromJson(Map<String, dynamic> json) {
    return OrderResponse(
      id: json['id'],
      fullName: json['fullname'],
      email: json['email'],
      phoneNumber: json['phone_number'],
      address: json['address'],
      note: json['note'],
      orderDate: json['order_date'] != null
          ? DateTime.parse(json['order_date'])
          : null,
      status: json['status'],
      totalMoney: (json['total_money'] as num).toDouble(),
      shippingMethod: json['shipping_method'],
      shippingAddress: json['shipping_address'],
      shippingDate: json['shipping_date'] != null
          ? DateTime.parse(json['shipping_date'])
          : null,
      trackingNumber: json['tracking_number'],
      paymentMethod: json['payment_method'],
      active: json['active'],
      userId: json['user_id'],
      orderDetails: (json['order_details'] as List? ?? [])
          .map((e) => OrderDetail.fromJson(e))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullname': fullName,
      'email': email,
      'phone_number': phoneNumber,
      'address': address,
      'note': note,
      'order_date': orderDate?.toIso8601String(),
      'status': status,
      'total_money': totalMoney,
      'shipping_method': shippingMethod,
      'shipping_address': shippingAddress,
      'shipping_date': shippingDate?.toIso8601String(),
      'tracking_number': trackingNumber,
      'payment_method': paymentMethod,
      'active': active,
      'user_id': userId,
      'order_details': orderDetails?.map((e) => e.toJson()).toList(),
    };
  }
}
