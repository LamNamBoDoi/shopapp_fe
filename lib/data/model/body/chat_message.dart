class ChatMessage {
  final int? id;
  final int chatRoomId;
  final int senderId;
  final int receiverId;
  final String senderType;
  final String? message;
  final String messageType;
  final bool? isRead;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? videoThumbnail;

  ChatMessage({
    this.id,
    required this.chatRoomId,
    required this.senderId,
    required this.receiverId,
    required this.senderType,
    this.message,
    required this.messageType,
    this.isRead,
    this.createdAt,
    this.updatedAt,
    this.videoThumbnail,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as int?,
      chatRoomId: json['chatRoomId'] ?? json['chat_room_id'] ?? 0,
      senderId: json['senderId'] ?? json['sender_id'] ?? 0,
      receiverId: json['receiverId'] ?? json['receiver_id'] ?? 0,
      senderType: json['senderType'] ?? json['sender_type'] ?? '',
      message: json['message'] as String?,
      messageType: json['messageType'] ?? json['message_type'] ?? '',
      isRead: json['isRead'] == null
          ? null
          : (json['isRead'] == 1 || json['isRead'] == true),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'])
              : null),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : (json['updated_at'] != null
              ? DateTime.tryParse(json['updated_at'].toString())
              : null),
      videoThumbnail: json['videoThumbnail'] ?? json['video_thumbnail'],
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
      'is_read': isRead == true ? 1 : 0,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'video_thumbnail': videoThumbnail,
    };
  }

  ChatMessage copyWith({
    int? id,
    int? chatRoomId,
    int? senderId,
    int? receiverId,
    String? senderType,
    String? message,
    String? messageType,
    bool? isRead,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? videoThumbnail,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      senderType: senderType ?? this.senderType,
      message: message ?? this.message,
      messageType: messageType ?? this.messageType,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      videoThumbnail: videoThumbnail ?? this.videoThumbnail,
    );
  }
}
