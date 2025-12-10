class NotificationModel {
  final int id;
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.data,
    required this.isRead,
    required this.createdAt,
  });

  NotificationModel copyWith({
    int? id,
    String? title,
    String? body,
    String? type,
    Map<String, dynamic>? data,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      data: data ?? this.data,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;

    // Handle different date formats from API
    try {
      if (json['createdAt'] is List) {
        final dateArray = json['createdAt'] as List;
        if (dateArray.length >= 6) {
          parsedDate = DateTime(
            (dateArray[0] as num).toInt(),
            (dateArray[1] as num).toInt(),
            (dateArray[2] as num).toInt(),
            (dateArray[3] as num).toInt(),
            (dateArray[4] as num).toInt(),
            dateArray.length > 5 ? (dateArray[5] as num).toInt() : 0,
          );
        } else {
          parsedDate = DateTime.now();
        }
      } else if (json['createdAt'] is String) {
        // String format: "2025-10-08T08:56:13"
        parsedDate = DateTime.parse(json['createdAt'] as String);
      } else {
        parsedDate = DateTime.now();
      }
    } catch (e) {
      print('Error parsing createdAt: $e');
      parsedDate = DateTime.now();
    }

    return NotificationModel(
      id: json['id'] as int,
      title: json['title'] ?? '',
      body: json['body'] ?? '',
      type: json['type'] ?? '',
      data:
          json['data'] != null ? Map<String, dynamic>.from(json['data']) : null,
      isRead: json['isRead'] ?? false,
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "title": title,
      "body": body,
      "type": type,
      "data": data,
      "isRead": isRead,
      "createdAt": createdAt.toIso8601String(),
    };
  }
}
