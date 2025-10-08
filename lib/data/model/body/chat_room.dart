import 'package:shopapp_v1/data/model/body/chat_message.dart';

class ChatRoom {
  int? id;
  int? customerId;
  int? adminId;
  bool? active;
  DateTime? createdAt;
  List<ChatMessage>? messages;

  ChatRoom({
    this.id,
    this.customerId,
    this.adminId,
    this.active,
    this.createdAt,
    this.messages,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customer_id': customerId,
      'admin_id': adminId,
      'active': active,
      'created_at': createdAt?.toIso8601String(),
      'messages': messages?.map((m) => m.toJson()).toList(),
    };
  }

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    return ChatRoom(
      id: json['id'],
      customerId: json['customer_id'],
      adminId: json['admin_id'],
      active: json['active'],
      createdAt: DateTime.parse(json['created_at']),
      messages: json['messages']
          ?.map<ChatMessage>((m) => ChatMessage.fromJson(m))
          .toList(),
    );
  }
}
