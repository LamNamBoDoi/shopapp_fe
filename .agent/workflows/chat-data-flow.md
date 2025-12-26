# 🔄 LUỒNG HOẠT ĐỘNG: SQLite → Cache → Hiển thị

## 📋 MỤC LỤC
1. [Khi mở chat lần đầu](#1-khi-mở-chat-lần-đầu)
2. [Load dữ liệu từ SQLite](#2-load-dữ-liệu-từ-sqlite)
3. [Hiển thị tin nhắn](#3-hiển-thị-tin-nhắn)
4. [Load cache ảnh/video](#4-load-cache-ảnhvideo)
5. [Khi scroll](#5-khi-scroll)

---

## 1. KHI MỞ CHAT LẦN ĐẦU

### **File: `chat_screen.dart`**

```dart
// Dòng 54-101: Khởi tạo chat
Future<void> _initChatRoomAndConnect() async {
  // Bước 1: Tạo/lấy chat room
  final room = await chatController.createOrGetRoom(...);
  chatRoomId = room?.id;

  if (chatRoomId != null) {
    // ✅ BƯỚC 2: Load từ DATABASE trước (INSTANT)
    await _loadFromDatabase();  // ← Ở đây!

    // Bước 3: Setup WebSocket
    websocketRepo.onConnected = () { ... };
    websocketRepo.connect();

    // Bước 4: Fetch từ server (background)
    await _loadFromServer();
  }
}
```

**Timeline:**
```
0ms:  User mở chat
      ↓
10ms: Load từ SQLite (dòng 68)
      ↓
50ms: Hiển thị tin nhắn (chỉ có URL)
      ↓
100ms: Kết nối WebSocket
      ↓
200ms: Fetch từ server (background)
      ↓
500ms: Ảnh/video bắt đầu load từ cache
```

---

## 2. LOAD DỮ LIỆU TỪ SQLITE

### **File: `chat_screen.dart` - Dòng 103-117**

```dart
Future<void> _loadFromDatabase() async {
  if (chatRoomId == null) return;

  // ✅ LẤY TIN NHẮN TỪ SQLITE
  final cachedMessages = await dbService.getMessages(
    roomId: chatRoomId!,
    limit: 30,  // Chỉ lấy 30 tin nhắn gần nhất
  );

  if (cachedMessages.isNotEmpty) {
    print('Loaded ${cachedMessages.length} messages from cache');
    
    // ✅ CẬP NHẬT VÀO CONTROLLER
    chatController.messages.clear();
    chatController.messages.addAll(cachedMessages);
    chatController.update();  // ← Trigger UI rebuild
  }
}
```

### **File: `chat_database_service.dart` - Dòng 138-160**

```dart
Future<List<ChatMessage>> getMessages({
  required int roomId,
  int limit = 50,
  int offset = 0,
}) async {
  final db = await database;

  // ✅ QUERY TỪ SQLITE
  final List<Map<String, dynamic>> maps = await db.query(
    TABLE_MESSAGES,
    where: 'chat_room_id = ?',
    whereArgs: [roomId],
    orderBy: 'created_at DESC',
    limit: limit,
    offset: offset,
  );

  // ✅ CONVERT MAP → ChatMessage OBJECT
  return maps.map((map) => _mapToMessage(map)).toList();
}
```

**Dữ liệu trong SQLite:**
```sql
SELECT * FROM messages WHERE chat_room_id = 1 LIMIT 30;

-- Kết quả:
id | message                        | message_type | created_at
---+--------------------------------+--------------+------------
1  | "Xin chào!"                    | TEXT         | 2025-12-24
2  | "/images/chat/abc123.jpg"      | IMAGE        | 2025-12-24
3  | "/videos/chat/xyz789.mp4"      | VIDEO        | 2025-12-24
```

**ChatMessage object:**
```dart
ChatMessage(
  id: 2,
  message: "/images/chat/abc123.jpg",  // ← CHỈ CÓ URL
  messageType: "IMAGE",
  // ... các field khác
)
```

---

## 3. HIỂN thị TIN NHẮN

### **File: `chat_screen.dart` - Dòng 460-520**

```dart
Widget build(BuildContext context) {
  return Scaffold(
    body: Column(
      children: [
        Expanded(
          // ✅ GETBUILDER: Lắng nghe thay đổi từ ChatController
          child: GetBuilder<ChatController>(builder: (chatCtl) {
            return ListView.builder(
              itemCount: chatCtl.messages.length,
              itemBuilder: (context, index) {
                final message = chatCtl.messages[index];
                
                // ✅ HIỂN THỊ MESSAGE BUBBLE
                return MessageBubbleWidget(
                  message: message,  // ← Truyền message vào
                  theme: theme,
                );
              },
            );
          }),
        ),
      ],
    ),
  );
}
```

### **File: `message_bubble_widget.dart` - Dòng 179-315**

```dart
Widget _buildMessageContent(ChatMessage message, ThemeData theme, bool isMe) {
  switch (message.messageType) {
    
    // ✅ HIỂN THỊ ẢNH
    case "IMAGE":
      final imageUrl = "${AppConstants.BASE_URL}${message.message}";
      // URL: https://server.com/images/chat/abc123.jpg
      
      return Image.network(
        imageUrl,  // ← CHƯA DÙNG CACHE!
        loadingBuilder: ...,
        errorBuilder: ...,
      );
    
    // ✅ HIỂN THỊ VIDEO
    case "VIDEO":
      final videoUrl = "${AppConstants.BASE_URL}${message.message}";
      // URL: https://server.com/videos/chat/xyz789.mp4
      
      return VideoPlayerWidget(
        videoUrl: videoUrl,  // ← Truyền URL vào
        isMe: isMe,
      );
    
    // ✅ HIỂN THỊ TEXT
    case "TEXT":
    default:
      return Text(message.message ?? '');
  }
}
```

---

## 4. LOAD CACHE ẢNH/VIDEO

### **A. ẢNH - CHƯA DÙNG CACHE (⚠️ CẦN SỬA)**

**Hiện tại (dòng 217):**
```dart
Image.network(imageUrl)  // ← KHÔNG cache, download lại mỗi lần
```

**Nên sửa thành:**
```dart
CachedNetworkImage(
  imageUrl: imageUrl,
  memCacheWidth: 400,
  memCacheHeight: 400,
  placeholder: (context, url) => CircularProgressIndicator(),
  errorWidget: (context, url, error) => Icon(Icons.broken_image),
)
```

**Cơ chế cache:**
```
Lần 1:
  Image.network(url)
    ↓
  CachedNetworkImage download từ server
    ↓
  Lưu vào: /data/data/.../cache/libCachedImageData/abc123.jpg
    ↓
  Hiển thị

Lần 2 (scroll lại):
  CachedNetworkImage kiểm tra cache
    ↓
  Tìm thấy: /data/data/.../cache/libCachedImageData/abc123.jpg
    ↓
  Load từ file local (NHANH)
    ↓
  Hiển thị
```

### **B. VIDEO - ĐÃ DÙNG CACHE ✅**

**File: `cached_video_player_widget.dart` - Dòng 58-101**

```dart
Future<void> _initializeVideo() async {
  print('🎬 [VIDEO] Initializing: ${widget.videoUrl}');

  // ✅ DOWNLOAD VÀ CACHE VIDEO
  final fileInfo = await DefaultCacheManager().downloadFile(
    widget.videoUrl,
  );

  // ✅ KIỂM TRA XEM CÓ TỪ CACHE KHÔNG
  final isFromCache = fileInfo.validTill.isAfter(DateTime.now());
  if (isFromCache) {
    print('✅ [VIDEO] Loaded from CACHE');
  } else {
    print('📥 [VIDEO] Downloaded NEW');
  }

  // ✅ SỬ DỤNG FILE LOCAL
  _controller = VideoPlayerController.file(File(fileInfo.file.path));
  await _controller!.initialize();
}
```

**Cơ chế cache:**
```
Lần 1:
  DefaultCacheManager().downloadFile(url)
    ↓
  Kiểm tra cache: KHÔNG CÓ
    ↓
  Download từ server (5-30 giây)
    ↓
  Lưu vào: /data/data/.../cache/libCachedVideoData/xyz789.mp4
    ↓
  VideoPlayerController.file(cachedFile)
    ↓
  Phát video

Lần 2 (scroll lại):
  DefaultCacheManager().downloadFile(url)
    ↓
  Kiểm tra cache: CÓ RỒI ✅
    ↓
  Trả về file local (INSTANT, <0.5s)
    ↓
  VideoPlayerController.file(cachedFile)
    ↓
  Phát video
```

---

## 5. KHI SCROLL

### **Scroll xuống:**
```
Widget ra khỏi viewport
  ↓
ListView.builder dispose widget
  ↓
VideoPlayerWidget dispose
  ↓
_controller?.dispose() (dòng 105)
  ↓
Controller bị hủy
```

### **Scroll lên lại:**
```
ListView.builder build widget
  ↓
VideoPlayerWidget initState()
  ↓
_initializeVideo() (dòng 39)
  ↓
DefaultCacheManager().downloadFile(url)
  ↓
Kiểm tra cache: CÓ ✅
  ↓
Load từ cache (NHANH)
  ↓
Hiển thị
```

**⚠️ Lưu ý:** Widget bị rebuild, nhưng **KHÔNG download lại** vì đã có cache!

---

## 📊 TỔNG KẾT LUỒNG

```
┌─────────────────────────────────────────────────────────┐
│ 1. User mở chat                                         │
└─────────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────────┐
│ 2. Load từ SQLite                                       │
│    - Query: SELECT * FROM messages WHERE room_id = 1    │
│    - Kết quả: List<ChatMessage> (chỉ có URL)           │
└─────────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────────┐
│ 3. Hiển thị tin nhắn                                    │
│    - ListView.builder                                   │
│    - MessageBubbleWidget                                │
└─────────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────────┐
│ 4. Load ảnh/video                                       │
│    - Ảnh: Image.network (CHƯA cache) ⚠️                │
│    - Video: CachedVideoPlayerWidget (ĐÃ cache) ✅      │
└─────────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────────┐
│ 5. Cache hoạt động                                      │
│    - Lần 1: Download → Lưu cache                        │
│    - Lần 2+: Load từ cache (NHANH)                      │
└─────────────────────────────────────────────────────────┘
```

---

## ⚠️ VẤN ĐỀ CẦN SỬA

### **Ảnh chưa dùng cache:**

**File cần sửa:** `message_bubble_widget.dart` - Dòng 217

**Từ:**
```dart
Image.network(imageUrl)
```

**Thành:**
```dart
CachedNetworkImage(
  imageUrl: imageUrl,
  memCacheWidth: 400,
  memCacheHeight: 400,
)
```

---

## 📝 CHECKLIST

- [x] SQLite lưu metadata (URL) ✅
- [x] Load tin nhắn từ SQLite ✅
- [x] Hiển thị tin nhắn trong ListView ✅
- [x] Video dùng cache ✅
- [ ] Ảnh dùng cache ⚠️ (Cần sửa)

---

**Cập nhật**: 2025-12-24
