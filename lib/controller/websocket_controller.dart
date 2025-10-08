import 'package:get/get.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/data/repository/websocket_repo.dart';

class WebsocketController extends GetxController {
  final WebsocketRepo repo;

  WebsocketController({required this.repo});

  final RxBool isConnected = false.obs;
  final RxList<ChatMessage> messages = <ChatMessage>[].obs;
  final RxBool isTyping = false.obs;
  final RxMap<String, dynamic> notificationData = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();

    // Gán callback để nhận message
    repo.onMessageReceived = (ChatMessage message) {
      messages.add(message);
    };

    // Gán callback khi người khác typing
    repo.onTypingReceived = (Map<String, dynamic> data) {
      isTyping.value = data['isTyping'] ?? false;
    };

    // Gán callback khi có thông báo
    repo.onNotificationReceived = (Map<String, dynamic> data) {
      notificationData.assignAll(data);
    };
  }

  void connect() {
    repo.connect();
    isConnected.value = true;
  }

  void disconnect() {
    repo.disconnect();
    isConnected.value = false;
  }

  void subscribeToRoom(int roomId) {
    repo.subscribeToRoom(roomId);
  }

  void subscribeToTyping(int roomId) {
    repo.subscribeToTyping(roomId);
  }

  void subscribeToNotifications(int userId) {
    repo.subscribeToNotifications(userId);
  }

  void sendMessage(int roomId, ChatMessage message) {
    repo.sendMessage(roomId, message);
  }

  void sendTyping(int roomId, int userId, bool typing) {
    repo.sendTyping(roomId, userId, typing);
  }

  void joinRoom(int roomId, int userId) {
    repo.joinRoom(roomId, userId);
  }

  void leaveRoom(int roomId, int userId) {
    repo.leaveRoom(roomId, userId);
  }
}
