import 'dart:convert';

import 'package:get/get.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/data/model/body/chat_room.dart';
import 'package:shopapp_v1/data/repository/chat_repo.dart';

class ChatController extends GetxController implements GetxService {
  final ChatRepo repo;
  ChatController({required this.repo});

  final List<ChatMessage> _messages = <ChatMessage>[];
  List<ChatMessage> get messages => _messages;
  final Rx<ChatRoom?> currentRoom = Rx<ChatRoom?>(null);

  /// Tạo hoặc lấy phòng chat, trả về ChatRoom hoặc null
  Future<ChatRoom?> createOrGetRoom(ChatRoom chatRoom) async {
    try {
      final response = await repo.createOrGetRoom(chatRoom);
      if (response.statusCode == 200) {
        var responseData = response.body["payload"];
        final room = ChatRoom.fromJson(responseData);
        currentRoom.value = room;
        return room;
      }
    } catch (e) {
      print("Error createOrGetRoom: $e");
    }
    return null;
  }

  /// Lấy lịch sử chat của phòng
  Future<void> getChatHistory(int roomId) async {
    try {
      final response = await repo.getChatHistory(roomId);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.body["payload"];
        messages
          ..clear()
          ..addAll(data.map((item) => ChatMessage.fromJson(item)));
      }
    } catch (e) {
      print("Error loading chat history: $e");
    }
    update();
  }

  /// Đánh dấu tin nhắn đã đọc
  Future<void> markAsRead(int messageId) async {
    try {
      await repo.markAsRead(messageId);
    } catch (e) {
      print("Error marking message as read: $e");
    }
  }

  void addMessage(ChatMessage message) {
    messages.add(message);
    update();
  }
}
