import 'dart:io';

import 'package:get/get.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/data/model/body/chat_room.dart';
import 'package:shopapp_v1/data/repository/chat_repo.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
import 'package:shopapp_v1/data/service/e2ee_crypto_service.dart';

class ChatController extends GetxController implements GetxService {
  final ChatRepo repo;
  ChatController({required this.repo});

  static const int MAX_MESSAGES_IN_MEMORY = 200; // Tăng từ 100 lên 200
  static const int MESSAGES_PER_PAGE = 30;
  static const int MESSAGES_TO_REMOVE =
      50; // Xóa 50 messages cũ nhất khi vượt limit

  final List<ChatMessage> _messages = <ChatMessage>[];
  List<ChatMessage> get messages => _messages;

  final Rx<ChatRoom?> currentRoom = Rx<ChatRoom?>(null);

  final E2EECryptoService e2eeService = Get.find<E2EECryptoService>();
  final E2eeApiService e2eeApiService = Get.find<E2eeApiService>();
  String? _adminPublicKey;
  String? get adminPublicKey => _adminPublicKey;
  final RxBool isE2eeEnabled = false.obs;

  int _currentPage = 0;
  bool _hasMoreMessages = true;
  bool _isLoadingMore = false;

  bool get hasMoreMessages => _hasMoreMessages;
  bool get isLoadingMore => _isLoadingMore;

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

  Future<void> getChatHistory(int roomId) async {
    try {
      _currentPage = 0;
      _hasMoreMessages = true;

      final response = await repo.getChatHistory(roomId);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.body["payload"];
        _messages.clear();
        _messages.addAll(data.map((item) => ChatMessage.fromJson(item)));
        _hasMoreMessages = data.length >= MESSAGES_PER_PAGE;
        _currentPage = 1;
      }
    } catch (e) {
      print("Error loading chat history: $e");
    }
    update();
  }

  Future<void> loadMoreMessages(int roomId) async {
    if (_isLoadingMore || !_hasMoreMessages) return;
    try {
      _isLoadingMore = true;
      update();

      await Future.delayed(const Duration(milliseconds: 500));

      // Implement API pagination when available
    } catch (e) {
      print("Error loading more messages: $e");
    } finally {
      _isLoadingMore = false;
      update();
    }
  }

  void _enforceMemoryLimit() {
    if (_messages.length > MAX_MESSAGES_IN_MEMORY) {
      final removeCount =
          _messages.length - MAX_MESSAGES_IN_MEMORY + MESSAGES_TO_REMOVE;
      // Xóa messages CŨ NHẤT từ đầu list (index 0)
      // Giữ lại messages MỚI NHẤT ở cuối list
      _messages.removeRange(0, removeCount);
      print("Memory optimization: Removed $removeCount old messages");
    }
  }

  void addMessage(ChatMessage message) {
    _messages.add(message);
    _enforceMemoryLimit();
    update();
  }

  Future<void> markAsRead(int messageId) async {
    try {
      await repo.markAsRead(messageId);
      final index = _messages.indexWhere((msg) => msg.id == messageId);
      if (index != -1) {
        _messages[index] = _messages[index].copyWith(isRead: true);
        update();
      }
    } catch (e) {
      print("Error marking message as read: $e");
    }
  }

  Future<void> fetchAdminPublicKey(int adminId) async {
    try {
      final publicKey = await e2eeApiService.getAdminPublicKey(adminId);

      if (publicKey != null) {
        _adminPublicKey = publicKey;
        isE2eeEnabled.value = true;
        print('✅ Admin E2EE enabled');
      } else {
        isE2eeEnabled.value = false;
        print('⚠️ Admin E2EE not enabled');
      }
    } catch (e) {
      print('❌ Error fetching admin public key: $e');
      isE2eeEnabled.value = false;
    }
  }

  Future<String> decryptMessage(ChatMessage message) async {
    try {
      if (message.encryptedMessage == null) {
        throw Exception('No encrypted message');
      }

      if (_adminPublicKey == null) {
        throw Exception('Admin public key not available');
      }

      return await e2eeApiService.decryptMessage(
        encryptedMessage: message.encryptedMessage!,
        senderPublicKey: _adminPublicKey!,
        roomId: message.chatRoomId,
      );
    } catch (e) {
      print('❌ Decryption failed: $e');
      return '🔒 [Failed to decrypt message]';
    }
  }

  Future<String?> sendImage(int roomId, File file) async {
    if (!file.existsSync()) {
      print("File không tồn tại!");
      return null;
    }
    int fileSizeInBytes = await file.length();
    double fileSizeInMB = fileSizeInBytes / (1024 * 1024);
    if (fileSizeInMB > 10) {
      print("File quá lớn! Vui lòng chọn ảnh dưới 10MB.");
      return null;
    }
    String extension = file.path.split('.').last.toLowerCase();
    List<String> allowedExtensions = ['jpg', 'jpeg', 'png', 'heic'];
    if (!allowedExtensions.contains(extension)) {
      print("Định dạng không hỗ trợ. Chỉ chấp nhận ảnh.");
      return null;
    }

    try {
      final response = await repo.uploadImage(roomId, file);
      if (response.statusCode == 200) {
        return response.body["payload"]["fileUrl"] as String;
      } else {
        print("Lỗi server: ${response.statusCode}");
      }
    } catch (e) {
      print("Lỗi upload: $e");
    }
    return null;
  }

  Future<String?> sendVideo(int roomId, File file) async {
    if (!file.existsSync()) {
      print("File không tồn tại!");
      return null;
    }
    int fileSizeInBytes = await file.length();
    double fileSizeInMB = fileSizeInBytes / (1024 * 1024);
    print("Video size: ${fileSizeInMB.toStringAsFixed(2)} MB");
    if (fileSizeInMB > 100) {
      print("Video quá lớn! Vui lòng chọn video dưới 100MB.");
      return null;
    }
    String extension = file.path.split('.').last.toLowerCase();
    List<String> allowedExtensions = [
      'mp4',
      'mov',
      'avi',
      'mkv',
      'm4v',
      '3gp',
      'webm'
    ];
    if (!allowedExtensions.contains(extension)) {
      print(
          "Định dạng không hỗ trợ. Chỉ chấp nhận: ${allowedExtensions.join(', ')}");
      return null;
    }

    print("Uploading video: ${file.path}");
    print("Extension: $extension");
    print("Room ID: $roomId");

    try {
      final response = await repo.uploadVideo(roomId, file);
      print("Upload response status: ${response.statusCode}");
      print("Upload response body: ${response.body}");
      if (response.statusCode == 200) {
        final fileUrl = response.body["payload"]["fileUrl"] as String?;
        if (fileUrl != null) {
          print("Upload thành công: $fileUrl");
          return fileUrl;
        }
      } else {
        final errorMessage = response.body["message"] ?? "Lỗi không xác định";
        print("Lỗi server: $errorMessage");
      }
    } catch (e) {
      print("Lỗi upload video: $e");
    }
    return null;
  }

  void clearMessages() {
    _messages.clear();
    _currentPage = 0;
    _hasMoreMessages = true;
    _isLoadingMore = false;
    update();
  }

  @override
  void onClose() {
    clearMessages();
    super.onClose();
  }
}
