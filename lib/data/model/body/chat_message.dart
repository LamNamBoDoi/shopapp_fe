class ChatMessage {
  int? id;
  int? chatRoomId;
  int? senderId;
  int? receiverId;
  String? senderType; // "CUSTOMER" or "ADMIN"
  String? message;
  String? messageType; // "TEXT", "IMAGE", "VIDEO"
  bool? isRead;
  DateTime? createdAt;

  ChatMessage({
    this.id,
    this.chatRoomId,
    this.senderId,
    this.receiverId,
    this.senderType,
    this.message,
    this.messageType,
    this.isRead,
    this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'],
      chatRoomId: json['chat_room_id'],
      receiverId: json['receiver_id'],
      senderId: json['sender_id'],
      senderType: json['sender_type'],
      message: json['message'],
      messageType: json['message_type'],
      isRead: json['is_read'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'chat_room_id': chatRoomId,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'sender_type': senderType,
      'message': message,
      'message_type': messageType,
      'read': isRead,
      'created_at': createdAt?.toIso8601String(),
    };
  }
}
