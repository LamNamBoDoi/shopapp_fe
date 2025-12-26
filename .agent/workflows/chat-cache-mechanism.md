# 📚 TÀI LIỆU: CƠ CHẾ CACHE TRONG CHAT

## 🎯 TỔNG QUAN

Hệ thống chat sử dụng **3 lớp cache** để tối ưu hiệu năng:

```
┌─────────────────────────────────────────┐
│  1. DATABASE CACHE (SQLite)             │
│     - Lưu tin nhắn (text + URL)         │
│     - Offline support                   │
│     - Vị trí: /data/data/.../databases/ │
└─────────────────────────────────────────┘
              ↓
┌─────────────────────────────────────────┐
│  2. IMAGE CACHE (cached_network_image)  │
│     - Lưu file ảnh thực tế              │
│     - Memory + Disk cache               │
│     - Vị trí: /data/data/.../cache/     │
└─────────────────────────────────────────┘
              ↓
┌─────────────────────────────────────────┐
│  3. VIDEO CACHE (flutter_cache_manager) │
│     - Lưu file video thực tế            │
│     - Disk cache                        │
│     - Vị trí: /data/data/.../cache/     │
└─────────────────────────────────────────┘
```

---

## 💾 1. DATABASE CACHE (SQLite)

### **Mục đích:**
- Lưu **metadata** của tin nhắn (text, URL, timestamp, sender...)
- Hỗ trợ **offline** - Xem tin nhắn khi không có mạng
- **KHÔNG** lưu file ảnh/video thực tế (chỉ lưu URL)

### **Vị trí:**
```
/data/data/com.example.shopapp_v1/databases/chat_database.db
```

### **Cấu trúc bảng:**
```sql
CREATE TABLE messages (
  id INTEGER PRIMARY KEY,
  chat_room_id INTEGER NOT NULL,
  sender_id INTEGER NOT NULL,
  receiver_id INTEGER NOT NULL,
  sender_type TEXT NOT NULL,
  message TEXT,              -- ← URL của ảnh/video hoặc text
  message_type TEXT NOT NULL, -- TEXT, IMAGE, VIDEO
  is_read INTEGER DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT
);
```

### **Ví dụ dữ liệu:**
```
id | message                        | message_type
---+--------------------------------+-------------
1  | "Xin chào!"                    | TEXT
2  | "/images/chat/abc123.jpg"      | IMAGE
3  | "/videos/chat/xyz789.mp4"      | VIDEO
```

### **Code sử dụng:**
```dart
// File: chat_database_service.dart

// Lưu tin nhắn
await ChatDatabaseService().insertMessage(message);

// Load tin nhắn (với pagination)
final messages = await ChatDatabaseService().getMessages(
  roomId: chatRoomId,
  limit: 50,    // Chỉ load 50 tin nhắn
  offset: 0,    // Từ vị trí 0
);

// Xóa tin nhắn cũ
await ChatDatabaseService().deleteOldMessages(daysToKeep: 30);
```

### **Kích thước:**
- 1000 tin nhắn: ~2-5 MB
- 10000 tin nhắn: ~20-50 MB

---

## 🖼️ 2. IMAGE CACHE (cached_network_image)

### **Mục đích:**
- Lưu **file ảnh thực tế** đã tải về
- Tránh download lại khi scroll
- Hỗ trợ cả **memory cache** (RAM) và **disk cache** (storage)

### **Vị trí:**
```
/data/data/com.example.shopapp_v1/cache/libCachedImageData/
├── abc123.jpg
├── def456.png
└── ...
```

### **Cơ chế hoạt động:**

#### **Lần đầu tiên:**
```
User mở tin nhắn có ảnh
  ↓
CachedNetworkImage nhận URL: "https://server.com/images/abc123.jpg"
  ↓
Kiểm tra cache: CHƯA CÓ
  ↓
Download ảnh từ server
  ↓
Lưu vào:
  - Memory cache (RAM): Để hiển thị nhanh
  - Disk cache (Storage): Để lưu lâu dài
  ↓
Hiển thị ảnh
```

#### **Lần sau:**
```
User scroll lại tin nhắn có ảnh
  ↓
CachedNetworkImage nhận URL: "https://server.com/images/abc123.jpg"
  ↓
Kiểm tra cache: ĐÃ CÓ ✅
  ↓
Load từ:
  - Memory cache (nếu còn trong RAM) → CỰC NHANH
  - Disk cache (nếu đã bị clear khỏi RAM) → NHANH
  ↓
Hiển thị ảnh NGAY LẬP TỨC (không cần download)
```

### **Code sử dụng:**
```dart
// File: cached_chat_image.dart

CachedNetworkImage(
  imageUrl: imageUrl,
  
  // Memory cache: Giới hạn kích thước trong RAM
  memCacheWidth: (width * 2).toInt(),
  memCacheHeight: (height * 2).toInt(),
  
  // Disk cache: Tự động lưu vào storage
  // (không cần config, tự động)
  
  // Placeholder khi đang load
  placeholder: (context, url) => CircularProgressIndicator(),
  
  // Error widget
  errorWidget: (context, url, error) => Icon(Icons.broken_image),
);
```

### **Quản lý cache:**
```dart
// Xóa cache của 1 ảnh
await CachedNetworkImage.evictFromCache(imageUrl);

// Xóa tất cả ảnh cache
await DefaultCacheManager().emptyCache();
```

### **Kích thước:**
- 100 ảnh: ~50-100 MB
- 1000 ảnh: ~500 MB - 1 GB

### **Thời gian lưu:**
- Mặc định: **30 ngày**
- Tự động xóa khi hết hạn
- Android có thể xóa khi thiếu dung lượng

---

## 🎬 3. VIDEO CACHE (flutter_cache_manager)

### **Mục đích:**
- Lưu **file video thực tế** đã tải về
- Tránh download lại khi scroll
- Chỉ hỗ trợ **disk cache** (không có memory cache vì video quá lớn)

### **Vị trí:**
```
/data/data/com.example.shopapp_v1/cache/libCachedVideoData/
├── xyz789.mp4
├── uvw012.mp4
└── ...
```

### **Cơ chế hoạt động:**

#### **Lần đầu tiên:**
```
User mở tin nhắn có video
  ↓
CachedVideoPlayerWidget nhận URL: "https://server.com/videos/xyz789.mp4"
  ↓
DefaultCacheManager().downloadFile(url)
  ↓
Kiểm tra cache: CHƯA CÓ
  ↓
Download video từ server (có thể mất 5-30 giây)
  ↓
Lưu vào: /data/data/.../cache/libCachedVideoData/xyz789.mp4
  ↓
VideoPlayerController.file(cachedFile)
  ↓
Phát video
```

#### **Lần sau:**
```
User scroll lại tin nhắn có video
  ↓
CachedVideoPlayerWidget nhận URL: "https://server.com/videos/xyz789.mp4"
  ↓
DefaultCacheManager().downloadFile(url)
  ↓
Kiểm tra cache: ĐÃ CÓ ✅
  ↓
Trả về file local: /data/data/.../cache/libCachedVideoData/xyz789.mp4
  ↓
VideoPlayerController.file(cachedFile)
  ↓
Phát video NGAY LẬP TỨC (không cần download)
```

### **Code sử dụng:**
```dart
// File: cached_video_player_widget.dart

Future<void> _initializeVideo() async {
  // Download và cache video
  final fileInfo = await DefaultCacheManager().downloadFile(
    widget.videoUrl,
  );

  // Sử dụng file đã cache
  _controller = VideoPlayerController.file(File(fileInfo.file.path));
  
  await _controller!.initialize();
}
```

### **Quản lý cache:**
```dart
// Xóa cache của 1 video
await DefaultCacheManager().removeFile(videoUrl);

// Xóa tất cả video cache
await DefaultCacheManager().emptyCache();
```

### **Kích thước:**
- 10 video: ~100-500 MB
- 50 video: ~500 MB - 2 GB

### **Thời gian lưu:**
- Mặc định: **30 ngày**
- Tự động xóa khi hết hạn

---

## 🔄 LUỒNG HOẠT ĐỘNG TỔNG THỂ

### **Khi gửi tin nhắn có ảnh:**

```
1. User chọn ảnh
     ↓
2. Upload lên server
     ↓
3. Server trả về URL: "/images/chat/abc123.jpg"
     ↓
4. Lưu URL vào DATABASE
     ↓
5. Hiển thị ảnh từ URL
     ↓
6. CachedNetworkImage tự động cache ảnh
```

### **Khi mở chat lần đầu:**

```
1. Load tin nhắn từ DATABASE (instant)
     ↓
2. Hiển thị tin nhắn (chỉ có URL)
     ↓
3. Với mỗi ảnh/video:
   - Kiểm tra cache
   - Nếu có: Load từ cache (nhanh)
   - Nếu không: Download và cache (chậm)
     ↓
4. Kết nối WebSocket để nhận tin nhắn mới
     ↓
5. Fetch tin nhắn mới từ server (background)
     ↓
6. Sync: Merge tin nhắn server + local
```

### **Khi scroll trong chat:**

```
User scroll lên/xuống
     ↓
ListView.builder render widget
     ↓
MessageBubbleWidget được build
     ↓
Nếu là ảnh:
  → CachedNetworkImage load từ cache ✅
     ↓
Nếu là video:
  → CachedVideoPlayerWidget load từ cache ✅
     ↓
Hiển thị NGAY, không cần download lại
```

---

## 📊 SO SÁNH 3 LOẠI CACHE

| Loại | Lưu gì | Vị trí | Kích thước | Thời gian |
|------|--------|--------|------------|-----------|
| **Database** | Metadata (URL, text) | `/databases/` | 2-50 MB | Vĩnh viễn |
| **Image Cache** | File ảnh | `/cache/libCachedImageData/` | 50-500 MB | 30 ngày |
| **Video Cache** | File video | `/cache/libCachedVideoData/` | 100 MB - 2 GB | 30 ngày |

---

## 🎯 LỢI ÍCH CỦA CACHE

### **1. Tốc độ:**
- Lần đầu: Download 5-10 giây
- Lần sau: Hiển thị <0.5 giây ✅

### **2. Tiết kiệm data:**
- Không cache: Tốn 10 MB mỗi lần scroll
- Có cache: Chỉ tốn lần đầu ✅

### **3. Offline support:**
- Không cache: Không có mạng = Không xem được
- Có cache: Vẫn xem được tin nhắn cũ ✅

### **4. Trải nghiệm tốt:**
- Scroll mượt mà
- Không bị lag
- Không phải chờ load

---

## 🧹 QUẢN LÝ VÀ DỌN DẸP

### **Tự động:**
- Cache ảnh/video tự xóa sau 30 ngày
- Android tự xóa khi thiếu dung lượng
- Gỡ app = Xóa tất cả cache

### **Thủ công:**
```dart
// Xóa tất cả cache
await ChatCleanupService().clearAllChatData();

// Xóa chỉ ảnh cache
await ChatCleanupService().clearImageCache();

// Xóa tin nhắn cũ hơn 30 ngày
await ChatCleanupService().clearOldMessages(daysToKeep: 30);
```

---

## 📍 VỊ TRÍ LƯU TRỮ

```
/data/data/com.example.shopapp_v1/
├── databases/
│   └── chat_database.db          ← Tin nhắn (metadata)
│
└── cache/
    ├── libCachedImageData/       ← File ảnh thực tế
    │   ├── abc123.jpg
    │   └── def456.png
    │
    └── libCachedVideoData/       ← File video thực tế
        ├── xyz789.mp4
        └── uvw012.mp4
```

**Đặc điểm:**
- ✅ Bảo mật cao (chỉ app truy cập được)
- ✅ Tự động xóa khi gỡ app
- ❌ Không xem được qua File Manager thông thường
- ❌ Cần ADB hoặc root để xem

---

## 💡 BEST PRACTICES

### **✅ NÊN:**
1. Sử dụng cache để tối ưu hiệu năng
2. Giới hạn số tin nhắn trong memory (pagination)
3. Cleanup tin nhắn cũ định kỳ
4. Cho user tùy chọn xóa cache

### **❌ KHÔNG NÊN:**
1. Lưu file ảnh/video vào database (quá lớn)
2. Load tất cả tin nhắn cùng lúc (tốn RAM)
3. Giữ cache vĩnh viễn (tốn dung lượng)
4. Lưu cache ở `/storage/emulated/0/` (không bảo mật)

---

## 🔧 TROUBLESHOOTING

### **Cache không hoạt động?**
```dart
// Kiểm tra xem có download không
print('Downloading: $imageUrl');

// Kiểm tra file đã cache
final file = await DefaultCacheManager().getFileFromCache(imageUrl);
if (file != null) {
  print('Cached: ${file.file.path}');
} else {
  print('Not cached');
}
```

### **Cache quá lớn?**
```dart
// Xem kích thước
final info = await ChatCleanupService().getStorageInfo();
print(info);

// Xóa cache cũ
await ChatCleanupService().clearOldMessages(daysToKeep: 7);
```

---

**Cập nhật**: 2025-12-24  
**Phiên bản**: 1.0.0
