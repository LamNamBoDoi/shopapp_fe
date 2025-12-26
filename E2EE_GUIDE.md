# 🔐 E2EE Implementation Guide - ShopApp Flutter

## 📋 Tổng Quan

Hướng dẫn implement End-to-End Encryption cho chat giữa khách hàng và admin.

**Đã có sẵn:**
- ✅ `E2EECryptoService` - Encryption/decryption logic
- ✅ `E2eeApiService` - API calls cho E2EE
- ✅ WebSocket-based chat system
- ✅ SQLite database caching

**Cần làm:** Update 5 files để integrate E2EE

---

## 📝 BƯỚC 1: Update ChatMessage Model

**File:** `lib/data/model/body/chat_message.dart`

Thêm E2EE fields vào class:

```dart
class ChatMessage {
  // ... existing fields ...
  
  // E2EE fields
  final bool? isE2ee;
  final String? encryptedMessage;
  final List<String>? searchTokens;
  final String? encryptedPreview;

  ChatMessage({
    // ... existing parameters ...
    this.isE2ee,
    this.encryptedMessage,
    this.searchTokens,
    this.encryptedPreview,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      // ... existing fields ...
      isE2ee: json['isE2ee'],
      encryptedMessage: json['encryptedMessage'],
      searchTokens: json['searchTokens'] != null 
          ? List<String>.from(json['searchTokens']) 
          : null,
      encryptedPreview: json['encryptedPreview'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // ... existing fields ...
      'isE2ee': isE2ee,
      'encryptedMessage': encryptedMessage,
      'searchTokens': searchTokens,
      'encryptedPreview': encryptedPreview,
    };
  }

  ChatMessage copyWith({
    // ... existing parameters ...
    bool? isE2ee,
    String? encryptedMessage,
    List<String>? searchTokens,
    String? encryptedPreview,
  }) {
    return ChatMessage(
      // ... existing fields ...
      isE2ee: isE2ee ?? this.isE2ee,
      encryptedMessage: encryptedMessage ?? this.encryptedMessage,
      searchTokens: searchTokens ?? this.searchTokens,
      encryptedPreview: encryptedPreview ?? this.encryptedPreview,
    );
  }
}
```

---

## 📝 BƯỚC 2: Update E2EEApiService

**File:** `lib/data/service/e2ee_api_service.dart`

Thêm 2 methods mới (nếu chưa có):

```dart
/// Send encrypted message via WebSocket
Future<void> sendEncryptedMessageViaWebSocket({
  required int roomId,
  required int receiverId,
  required String plainMessage,
  required String recipientPublicKey,
  required WebsocketRepo websocketRepo,
  String messageType = 'TEXT',
}) async {
  try {
    // 1. Encrypt message
    final encrypted = await _cryptoService.encryptMessage(
      message: plainMessage,
      recipientPublicKey: recipientPublicKey,
      conversationId: 'room_$roomId',
    );

    // 2. Create encrypted ChatMessage
    final encryptedChatMessage = ChatMessage(
      chatRoomId: roomId,
      senderId: Get.find<UserController>().userCurrent.id ?? 0,
      receiverId: receiverId,
      senderType: 'CUSTOMER',
      message: null,  // No plaintext
      messageType: messageType,
      isRead: false,
      isE2ee: true,
      encryptedMessage: encrypted['encryptedMessage'],
      searchTokens: encrypted['searchTokens'],
      encryptedPreview: encrypted['encryptedPreview'],
    );

    // 3. Send via WebSocket
    websocketRepo.sendMessage(roomId, encryptedChatMessage);
    
    print('✅ Encrypted message sent via WebSocket');
  } catch (e) {
    print('❌ Error sending encrypted message: $e');
    rethrow;
  }
}

/// Decrypt received message
Future<String> decryptMessage({
  required String encryptedMessage,
  required String senderPublicKey,
  required int roomId,
}) async {
  try {
    return await _cryptoService.decryptMessage(
      encryptedMessage: encryptedMessage,
      senderPublicKey: senderPublicKey,
      conversationId: 'room_$roomId',
    );
  } catch (e) {
    print('❌ Decryption failed: $e');
    return '[Failed to decrypt message]';
  }
}
```

---

## 📝 BƯỚC 3: Update ChatController

**File:** `lib/controller/chat_controller.dart`

### 3.1 Thêm E2EEApiService:

```dart
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';

class ChatController extends GetxController implements GetxService {
  final ChatRepo repo;
  final E2eeApiService e2eeApiService = Get.find<E2eeApiService>();

  // ... existing code ...

  // E2EE state
  String? _adminPublicKey;
  final RxBool isE2eeEnabled = false.obs;
}
```

### 3.2 Thêm method fetch admin public key:

```dart
/// Get admin's public key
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
```

### 3.3 Thêm method decrypt message:

```dart
/// Decrypt received message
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
```

---

## 📝 BƯỚC 4: Update ChatScreen

**File:** `lib/screen/chat/chat_screen.dart`

### 4.1 Thêm import:

```dart
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
```

### 4.2 Thêm biến trong State:

```dart
class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  // ... existing variables ...
  
  late final E2eeApiService _e2eeApiService;
  
  @override
  void initState() {
    super.initState();
    chatController = Get.find<ChatController>();
    websocketRepo = Get.find<WebsocketRepo>();
    dbService = Get.find<ChatDatabaseService>();
    _e2eeApiService = Get.find<E2eeApiService>();  // ← Thêm dòng này
    
    _initChatRoomAndConnect();
    _setupScrollListener();
  }
}
```

### 4.3 Update `_initChatRoomAndConnect()`:

Thêm sau dòng `chatRoomId = room?.id;`:

```dart
Future<void> _initChatRoomAndConnect() async {
  try {
    final room = await chatController.createOrGetRoom(
      ChatRoom(
        customerId: currentUserId,
        adminId: adminId,
        active: true,
        createdAt: DateTime.now(),
      ),
    );
    chatRoomId = room?.id;

    if (chatRoomId != null) {
      // 🔐 Fetch admin's public key for E2EE
      await chatController.fetchAdminPublicKey(adminId);
      
      // ... rest of existing code ...
      
      websocketRepo.onMessageReceived = (ChatMessage message) async {
        print('📩 [WEBSOCKET] Message received');

        try {
          // 🔐 Check if E2EE message
          if (message.isE2ee == true) {
            await _handleE2EEMessage(message);
          } else {
            _handlePlaintextMessage(message);
          }
        } catch (e, stackTrace) {
          print('❌ Error handling message: $e');
          print('Stack trace: $stackTrace');
        }

        _scrollToBottom();
      };
      
      // ... rest of existing code ...
    }
  } catch (e) {
    print('Lỗi lấy room chat: $e');
  }
}
```

### 4.4 Thêm message handlers:

```dart
/// Handle encrypted message
Future<void> _handleE2EEMessage(ChatMessage message) async {
  try {
    print('📩 [E2EE] Encrypted message received');
    
    // Decrypt message
    final decryptedText = await chatController.decryptMessage(message);
    
    // Create decrypted message for display
    final decryptedMessage = message.copyWith(
      message: decryptedText,
    );
    
    chatController.addMessage(decryptedMessage);
    await dbService.insertMessage(decryptedMessage);
    
    print('✅ [E2EE] Message decrypted: $decryptedText');
  } catch (e) {
    print('❌ [E2EE] Failed to decrypt: $e');
    
    // Show error message
    final errorMessage = message.copyWith(
      message: '🔒 [Encrypted message - failed to decrypt]',
    );
    chatController.addMessage(errorMessage);
  }
}

/// Handle plaintext message
void _handlePlaintextMessage(ChatMessage message) {
  print('📩 [PLAINTEXT] Message: ${message.message}');
  
  chatController.addMessage(message);
  dbService.insertMessage(message);
}
```

### 4.5 **REPLACE `_sendMessage()` method** (dòng 214-233):

```dart
Future<void> _sendMessage({
  String? messageText,
  String messageType = 'TEXT',
}) async {
  final text = (messageText ?? _messageController.text).trim();
  if ((text.isEmpty && messageType == 'TEXT') || chatRoomId == null) return;

  _messageController.clear();
  FocusScope.of(context).unfocus();

  try {
    // 🔐 Check if E2EE enabled and message is TEXT
    if (chatController.isE2eeEnabled.value && messageType == 'TEXT') {
      // Send encrypted message
      print('🔐 Sending encrypted message...');
      
      if (chatController._adminPublicKey == null) {
        _showSnackbar('E2EE not ready');
        return;
      }
      
      await _e2eeApiService.sendEncryptedMessageViaWebSocket(
        roomId: chatRoomId!,
        receiverId: adminId,
        plainMessage: text,
        recipientPublicKey: chatController._adminPublicKey!,
        websocketRepo: websocketRepo,
        messageType: messageType,
      );
      
      print('✅ Encrypted message sent');
    } else {
      // Send plaintext message (fallback or for media)
      print('📤 Sending plaintext message...');
      
      final newMessage = ChatMessage(
        chatRoomId: chatRoomId!,
        senderId: currentUserId,
        receiverId: adminId,
        senderType: "CUSTOMER",
        message: text,
        messageType: messageType,
        isRead: false,
        isE2ee: false,
      );

      websocketRepo.sendMessage(chatRoomId!, newMessage);
    }

    _scrollToBottom();
    setState(() {});
  } catch (e) {
    print('❌ Error sending message: $e');
    _showSnackbar('Failed to send message');
  }
}
```

---

## 📝 BƯỚC 5: Update MessageBubbleWidget

**File:** `lib/screen/chat/widget/message_bubble_widget.dart`

Thêm E2EE indicator:

```dart
Widget build(BuildContext context) {
  return Align(
    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      // ... existing styling ...
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🔐 E2EE Indicator
          if (message.isE2ee == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock,
                    size: 12,
                    color: Colors.green[700],
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Encrypted',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.green[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          
          // Message content
          Text(
            message.message ?? '',
            style: TextStyle(
              color: message.message?.startsWith('🔒') == true 
                  ? Colors.red 
                  : Colors.black87,
            ),
          ),
          
          // ... existing timestamp ...
        ],
      ),
    ),
  );
}
```

---

## 📝 BƯỚC 6: Initialize Services in main.dart

**File:** `lib/main.dart`

```dart
import 'package:shopapp_v1/data/service/e2ee_crypto_service.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // ... existing Firebase init ...

  // 🔐 Initialize E2EE Crypto Service
  final e2eeCryptoService = E2EECryptoService(
    secureStorage: const FlutterSecureStorage(),
  );
  await e2eeCryptoService.initializeKeys();
  Get.put(e2eeCryptoService, permanent: true);
  print('✅ E2EE Crypto Service initialized');

  // ... existing dependency injection ...
  
  // 🔐 Initialize E2EE API Service (after ApiClient is registered)
  final apiClient = Get.find<ApiClient>();
  final e2eeApiService = E2eeApiService(apiClient: apiClient);
  Get.put(e2eeApiService, permanent: true);
  print('✅ E2EE API Service initialized');

  runApp(MyApp());
}
```

---

## ✅ Testing Checklist

### Phase 1: Setup
- [ ] App starts without errors
- [ ] E2EE services initialized
- [ ] Keys generated on first run

### Phase 2: Send Message
- [ ] Open chat with admin
- [ ] Admin public key fetched
- [ ] Send text message
- [ ] Message encrypted before sending
- [ ] Check console logs for "🔐 Sending encrypted message..."

### Phase 3: Receive Message
- [ ] Receive message from admin
- [ ] Message decrypted successfully
- [ ] Plaintext displayed in UI
- [ ] Lock icon shown

### Phase 4: Error Handling
- [ ] Admin E2EE not enabled → fallback to plaintext
- [ ] Decryption fails → show error message

---

## 🐛 Troubleshooting

### Issue: "_adminPublicKey is private"
**Solution:** Make it public in ChatController:
```dart
String? adminPublicKey;  // Remove underscore
```

### Issue: "Failed to decrypt message"
**Check:**
1. Admin public key fetched? Check console logs
2. Conversation ID matches? Should be `'room_$roomId'`
3. Server sending encrypted message correctly?

---

## 📚 Summary

**Files updated:** 5 files  
**New methods added:** 6 methods  
**Estimated time:** 4-6 hours

**Architecture:**
```
ChatScreen → E2EEApiService → E2EECryptoService
     ↓              ↓                ↓
WebSocket      API Client      Encryption
```

**Good luck! 🚀**
