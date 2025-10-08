import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shopapp_v1/controller/order_controller.dart';
import 'package:shopapp_v1/controller/product_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/model/body/order.dart';
import 'package:shopapp_v1/data/model/body/payment.dart';
import 'package:shopapp_v1/data/model/body/product.dart'; // Thêm import để dùng Product trong summary
import 'package:shopapp_v1/data/model/user.dart';
import 'package:shopapp_v1/screen/cart/payment_webview.dart';
import 'package:shopapp_v1/utils/app_constants.dart';
import 'package:shopapp_v1/view/custom_button.dart';
import 'package:shopapp_v1/view/custom_snackbar.dart';
import 'package:shopapp_v1/view/drop_down_ui.dart';
import 'package:shopapp_v1/view/text_field_ui.dart'; // Giả sử bạn update TextFieldUI thành TextFormField cho validation

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>(); // Thêm Form validation
  TextEditingController fullnameCtl = TextEditingController();
  TextEditingController emailCtl = TextEditingController();
  TextEditingController phoneNumberCtl = TextEditingController();
  TextEditingController streetCtl = TextEditingController(); // Địa chỉ chi tiết
  TextEditingController wardCtl = TextEditingController(); // Phường/Xã
  TextEditingController cityCtl = TextEditingController();
  TextEditingController noteCtl = TextEditingController();
  TextEditingController promoCodeCtl =
      TextEditingController(); // Thêm promo code
  RxString selectedShipMethod = "Thường (Normal)".obs;
  RxString selectedPaymentMethod = "Thanh toán khi nhận hàng (COD)".obs;
  RxDouble shipFee = 30000.0.obs; // Reactive phí ship
  RxDouble discount = 0.0.obs; // Reactive giảm giá từ promo
  User user = Get.find<UserController>().userCurrent;
  List<String> shipMethod = ["Thường (Normal)", "Nhanh (Express)"];
  Map<String, String> paymentMethodMap = {
    "Thanh toán khi nhận hàng (COD)": "COD",
    "Chuyển khoản ngân hàng": "BANK_TRANSFER",
    "Thẻ tín dụng/ghi nợ": "CARD",
    "Ví Momo": "MOMO",
    "Ví ZaloPay": "ZALOPAY",
    "VNPay": "VNPAY"
  };
  final OrderController orderCtl = Get.find<OrderController>();

  @override
  void initState() {
    super.initState();
    fullnameCtl.text = user.fullname ?? "";
    phoneNumberCtl.text = user.phoneNumber ?? "";
    if (user.address != null && user.address!.isNotEmpty) {
      final parts = user.address!.split(',').map((e) => e.trim()).toList();

      if (parts.isNotEmpty) streetCtl.text = parts[0]; // Số nhà, đường
      if (parts.length > 1) wardCtl.text = parts[1]; // Phường/Xã
      if (parts.length > 2) cityCtl.text = parts[2]; // Thành phố/Tỉnh
    }
    // emailCtl.text = user.email ?? ""; // Thêm email từ user nếu có
  }

  // Hàm tính phí ship dựa trên method
  void _updateShipFee(String? method) {
    if (method == "Thường (Normal)") {
      shipFee.value = 20000.0;
    } else if (method == "Nhanh (Express)") {
      shipFee.value = 40000.0;
    }
  }

  void _applyPromo() {
    String code = promoCodeCtl.text.trim().toUpperCase();
    if (code == "SAVE10") {
      discount.value = Get.find<ProductController>().totalMoney.value * 0.1;
      showCustomFlash("Áp dụng mã giảm 10% thành công!", Get.context!,
          isError: false);
    } else {
      discount.value = 0.0;
      showCustomFlash("Mã giảm giá không hợp lệ!", Get.context!, isError: true);
    }
  }

  double get _finalTotal {
    final subtotal = Get.find<ProductController>().totalMoney.value;
    return subtotal + shipFee.value - discount.value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Thanh toán"),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.primaryColorDark,
      ),
      body: Form(
        // Wrap bằng Form cho validation
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Section: Thông tin nhận hàng (như ShopBe: Card đơn giản)
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.person_outline,
                            color: theme.primaryColor, size: 20),
                        const SizedBox(width: 8),
                        const Text("Thông tin nhận hàng",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFieldUI(
                      controller: fullnameCtl,
                      icon: const Icon(Icons.person_2_outlined),
                      title: "Họ và tên *",
                      hint: "Nguyễn Văn A",
                      validator: (value) => value?.isEmpty ?? true
                          ? 'Vui lòng nhập họ tên'
                          : null, // Thêm validator
                    ),
                    const SizedBox(height: 12),
                    TextFieldUI(
                      controller: phoneNumberCtl,
                      icon: const Icon(Icons.phone_android_outlined),
                      title: "Số điện thoại *",
                      hint: "0123456789",
                      validator: (value) =>
                          value?.isEmpty ?? true || value!.length < 10
                              ? 'Số điện thoại không hợp lệ'
                              : null,
                    ),
                  ],
                ),
              ),

              // Section: Địa chỉ (như ShopBe: Compact)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            color: theme.primaryColor, size: 20),
                        const SizedBox(width: 8),
                        const Text("Địa chỉ giao hàng",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFieldUI(
                      controller: streetCtl,
                      icon: const Icon(Icons.home_outlined),
                      title: "Số nhà, đường *",
                      hint: "123 Đường ABC",
                      validator: (value) => value?.isEmpty ?? true
                          ? 'Vui lòng nhập địa chỉ'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFieldUI(
                      controller: wardCtl,
                      icon: const Icon(Icons.location_city_outlined),
                      title: "Phường/Xã *",
                      hint: "Phường 1",
                      validator: (value) => value?.isEmpty ?? true
                          ? 'Vui lòng chọn phường'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFieldUI(
                      controller: cityCtl,
                      icon: const Icon(Icons.map_outlined),
                      title: "Tỉnh/Thành phố *",
                      hint: "TP. Hồ Chí Minh",
                      validator: (value) =>
                          value?.isEmpty ?? true ? 'Vui lòng chọn tỉnh' : null,
                    ),
                  ],
                ),
              ),

              // Section: Ghi chú (optional, compact)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.note_add_outlined,
                            color: theme.primaryColor, size: 20),
                        const SizedBox(width: 8),
                        const Text("Ghi chú đơn hàng",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFieldUI(
                      controller: noteCtl,
                      title: "Ghi chú",
                      hint: "Hàng dễ vỡ, giao giờ sáng",
                      maxLines: 2,
                    ),
                  ],
                ),
              ),

              // Section: Vận chuyển & Thanh toán (như ShopBe: Radio-like dropdown)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Phương thức",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 16),
                    Obx(() => DropDownUi(
                          title: "Phương thức vận chuyển *",
                          items: shipMethod,
                          selectedValue: selectedShipMethod.value,
                          onChanged: (value) {
                            selectedShipMethod.value = value ?? "";
                            _updateShipFee(value); // Update phí ship
                          },
                        )),
                    const SizedBox(height: 12),
                    Obx(() => DropDownUi(
                          title: "Phương thức thanh toán *",
                          items: paymentMethodMap.keys.toList(),
                          selectedValue: selectedPaymentMethod.value,
                          onChanged: (value) {
                            selectedPaymentMethod.value = value ?? "";
                          },
                        )),
                  ],
                ),
              ),

              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextFieldUI(
                        controller: promoCodeCtl,
                        title: "Mã giảm giá",
                        hint: "Nhập mã SAVE10",
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        flex: 2,
                        child: SizedBox(
                          width: 100,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  Theme.of(context).colorScheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 3,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            onPressed: () {
                              _applyPromo();
                            },
                            child: Text(
                              "Áp dụng",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        )),
                  ],
                ),
              ),

              Container(
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: theme.colorScheme.outline.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              color: theme.primaryColor, size: 20),
                          const SizedBox(width: 8),
                          const Text("Sản phẩm trong đơn",
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    Obx(() {
                      final ctl = Get.find<ProductController>();
                      return Column(
                        children: [
                          ...ctl.listCartItem.take(3).map((cartItem) {
                            Product? product;
                            try {
                              product = ctl.listProducts
                                  .firstWhere((p) => p.id == cartItem.id);
                            } catch (e) {}
                            if (product == null) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.network(
                                      "${AppConstants.BASE_URL}${AppConstants.GET_PRODUCT}/images/${product.thumbnail}",
                                      width: 40,
                                      height: 40,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 40,
                                        height: 40,
                                        color: Colors.grey[300],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(product.name ?? '',
                                            style:
                                                const TextStyle(fontSize: 14),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis),
                                        Text(
                                          "${cartItem.quantity} x ${product.price?.toStringAsFixed(0)}₫",
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: theme.colorScheme.onSurface
                                                  .withOpacity(0.6)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                      "${(cartItem.quantity * (product.price ?? 0)).toStringAsFixed(0)}₫",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w500)),
                                ],
                              ),
                            );
                          }).toList(),
                          if (ctl.listCartItem.length > 3)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: TextButton(
                                onPressed: () {},
                                child: Text(
                                    "Xem thêm ${ctl.listCartItem.length - 3} sản phẩm",
                                    style:
                                        TextStyle(color: theme.primaryColor)),
                              ),
                            ),
                          const Divider(height: 1),
                          // Summary rows
                          _buildSummaryRow(
                              "Tạm tính",
                              Get.find<ProductController>().totalMoney.value,
                              false),
                          _buildSummaryRow(
                              "Phí vận chuyển", shipFee.value, false),
                          if (discount.value > 0)
                            _buildSummaryRow("Giảm giá", -discount.value, true),
                          const Divider(height: 1),
                          _buildSummaryRow(
                              "Tổng thanh toán", _finalTotal, true),
                        ],
                      );
                    }),
                  ],
                ),
              ),
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: CustomButton(
                    labelButton: "Đặt hàng",
                    onTap: () {
                      String selectedPaymentKey =
                          paymentMethodMap[selectedPaymentMethod.value] ??
                              "COD";

                      if (_formKey.currentState?.validate() ?? false) {
                        final orderAddress =
                            "${streetCtl.text}, ${wardCtl.text}, ${cityCtl.text}";
                        orderCtl
                            .createOrder(Order(
                          userId: user.id,
                          fullname: fullnameCtl.text,
                          email: emailCtl.text,
                          phoneNumber: phoneNumberCtl.text,
                          address: orderAddress,
                          note: noteCtl.text,
                          shippingMethod: selectedShipMethod.value,
                          paymentMethod: selectedPaymentKey,
                          active: true,
                          totalMoney: _finalTotal,
                          listCartItem:
                              Get.find<ProductController>().listCartItem,
                        ))
                            .then((value) {
                          if (orderCtl.paymentCurrent?.paymentUrl != null) {
                            String getSuccessUrl(String paymentMethod) {
                              switch (paymentMethod) {
                                case 'VNPAY':
                                  return "${AppConstants.NGROK}/api/v1/payments/vnpay-return";
                                case 'MOMO':
                                  return "${AppConstants.NGROK}/api/v1/payments/momo-return";
                                case 'ZALOPAY':
                                  return "${AppConstants.NGROK}/api/v1/payment-result";
                                default:
                                  return "${AppConstants.NGROK}/api/v1/payments/success";
                              }
                            }

                            Get.to(() => PaymentWebView(
                                  url:
                                      orderCtl.paymentCurrent?.paymentUrl ?? "",
                                  successUrl: getSuccessUrl(selectedPaymentKey),
                                ))?.then((result) async {
                              await orderCtl
                                  .getPaymentStatus(
                                      orderCtl.paymentCurrent?.orderId ?? 0)
                                  .then((_) {
                                if (orderCtl.paymentResponse?.status ==
                                    PaymentStatus.success) {
                                  showCustomFlash(
                                      "Đặt hàng và thanh toán thành công!",
                                      Get.context!,
                                      isError: false);
                                  Get.find<ProductController>().clearCart();
                                  Get.back();
                                } else {
                                  showCustomFlash(
                                      "Đặt hàng thất bại!", Get.context!,
                                      isError: true);
                                }
                              });

                              Get.back();
                            });
                          } else {
                            showCustomFlash(
                                "Đặt hàng thành công!", Get.context!,
                                isError: false);
                            Get.find<ProductController>().clearCart();
                            Get.back();
                          }
                        });
                      }
                    },
                  )),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, double amount, bool isBold) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14)),
          Text(
            "${amount.toStringAsFixed(0)}₫",
            style: TextStyle(
              fontSize: 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: isBold ? Colors.orange : null,
            ),
          ),
        ],
      ),
    );
  }
}
