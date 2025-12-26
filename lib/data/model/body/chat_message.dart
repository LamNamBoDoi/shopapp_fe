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
  final bool? isE2ee;
  final String? encryptedMessage;
  final List<String>? searchTokens;
  final String? encryptedPreview;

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
    this.isE2ee,
    this.encryptedMessage,
    this.searchTokens,
    this.encryptedPreview,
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
      isE2ee: json['isE2ee'] == true ||
          json['is_e2ee'] == true ||
          json['is_e2ee'] == 1,
      encryptedMessage: json['encryptedMessage'] ?? json['encrypted_message'],
      searchTokens: json['searchTokens'] != null
          ? List<String>.from(json['searchTokens'])
          : (json['search_tokens'] != null
              ? List<String>.from(json['search_tokens'])
              : null),
      encryptedPreview: json['encryptedPreview'] ?? json['encrypted_preview'],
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
      'is_e2ee': isE2ee,
      'encrypted_message': encryptedMessage,
      'search_tokens': searchTokens,
      'encrypted_preview': encryptedPreview,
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
    bool? isE2ee,
    String? encryptedMessage,
    List<String>? searchTokens,
    String? encryptedPreview,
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
      isE2ee: isE2ee ?? this.isE2ee,
      encryptedMessage: encryptedMessage ?? this.encryptedMessage,
      searchTokens: searchTokens ?? this.searchTokens,
      encryptedPreview: encryptedPreview ?? this.encryptedPreview,
    );
  }
}
