class Payment {
  final int? id;
  final int? orderId;
  final String? paymentMethod;
  final int? amount;
  final PaymentStatus? status;
  final String? paymentUrl; // thêm dòng này
  final String? transactionNo;
  final String? orderInfo;
  final String? bankCode;
  final String? responseCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Payment({
    this.id,
    this.orderId,
    this.paymentMethod,
    this.amount,
    this.status,
    this.paymentUrl, // thêm đây
    this.transactionNo,
    this.orderInfo,
    this.bankCode,
    this.responseCode,
    this.createdAt,
    this.updatedAt,
  });

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: json['payment_id']
          as int?, // Lưu ý: trong JSON là payment_id chứ không phải id
      orderId: json['order_id'] as int?,
      paymentMethod: json['payment_method'] as String?,
      amount: json['amount'] as int?,
      status: _statusFromString(json['status'] as String?),
      paymentUrl: json['payment_url'] as String?, // parse trường này
      transactionNo: json['transaction_no'] as String?,
      orderInfo: json['order_info'] as String?,
      bankCode: json['bank_code'] as String?,
      responseCode: json['response_code'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'payment_id': id, // chú ý map lại key theo JSON
        'order_id': orderId,
        'payment_method': paymentMethod,
        'amount': amount,
        'status': status != null ? _statusToString(status!) : null,
        'payment_url': paymentUrl,
        'transaction_no': transactionNo,
        'order_info': orderInfo,
        'bank_code': bankCode,
        'response_code': responseCode,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  static PaymentStatus? _statusFromString(String? status) {
    switch (status) {
      case 'pending':
        return PaymentStatus.pending;
      case 'success':
        return PaymentStatus.success;
      case 'failed':
        return PaymentStatus.failed;
      case 'refunded':
        return PaymentStatus.refunded;
      case 'cancelled':
        return PaymentStatus.cancelled;
      default:
        return null;
    }
  }

  static String? _statusToString(PaymentStatus status) {
    return status.toString().split('.').last;
  }
}

enum PaymentStatus {
  pending,
  success,
  failed,
  refunded,
  cancelled,
}
