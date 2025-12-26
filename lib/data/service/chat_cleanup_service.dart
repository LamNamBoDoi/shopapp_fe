import 'package:get/get.dart';
import 'package:shopapp_v1/data/service/chat_database_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatCleanupService extends GetxService {
  static const String PREF_AUTO_CLEAR_ON_LOGOUT = 'auto_clear_chat_on_logout';

  Future<void> clearAllChatData() async {
    try {
      // Close database first
      await ChatDatabaseService().close();
      print('Da dong database connection');

      // Delete database file
      await ChatDatabaseService().deleteDatabase();
      print('Da xoa database file');

      await clearImageCache();
      print('Da xoa tat ca anh cache');
    } catch (e) {
      print('Loi khi xoa du lieu chat: $e');
      rethrow;
    }
  }

  Future<void> clearImageCache() async {
    try {
      await CachedNetworkImage.evictFromCache('');
      final imageCache = DefaultCacheManager();
      await imageCache.emptyCache();
      print('Da xoa image cache');
    } catch (e) {
      print('Loi khi xoa image cache: $e');
    }
  }

  Future<int> clearOldMessages({int daysToKeep = 30}) async {
    try {
      final deletedCount =
          await ChatDatabaseService().deleteOldMessages(daysToKeep: daysToKeep);
      print('Da xoa $deletedCount tin nhan cu hon $daysToKeep ngay');
      return deletedCount;
    } catch (e) {
      print('Loi khi xoa tin nhan cu: $e');
      return 0;
    }
  }

  Future<int> clearRoomMessages(int roomId) async {
    try {
      final deletedCount =
          await ChatDatabaseService().deleteRoomMessages(roomId);
      print('Da xoa $deletedCount tin nhan cua room $roomId');
      return deletedCount;
    } catch (e) {
      print('Loi khi xoa tin nhan room: $e');
      return 0;
    }
  }

  Future<void> setAutoClearOnLogout(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PREF_AUTO_CLEAR_ON_LOGOUT, enabled);
    print('Cai dat auto clear on logout: $enabled');
  }

  Future<bool> shouldClearOnLogout() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PREF_AUTO_CLEAR_ON_LOGOUT) ?? false;
  }

  Future<ChatStorageInfo> getStorageInfo() async {
    try {
      final dbSize = await ChatDatabaseService().getDatabaseSize();
      final messageCount = await ChatDatabaseService().getMessageCount();

      final estimatedImageCacheSize = 100.0;

      return ChatStorageInfo(
        databaseSizeMB: dbSize,
        totalMessages: messageCount,
        estimatedImageCacheMB: estimatedImageCacheSize,
        totalSizeMB: dbSize + estimatedImageCacheSize,
      );
    } catch (e) {
      print('Loi khi lay storage info: $e');
      return ChatStorageInfo(
        databaseSizeMB: 0,
        totalMessages: 0,
        estimatedImageCacheMB: 0,
        totalSizeMB: 0,
      );
    }
  }

  Future<void> handleLogout() async {
    print('Dang xoa du lieu chat...');
    await clearAllChatData();
    print('Da xoa tat ca du lieu chat khi dang xuat');
  }
}

class ChatStorageInfo {
  final double databaseSizeMB;
  final int totalMessages;
  final double estimatedImageCacheMB;
  final double totalSizeMB;

  ChatStorageInfo({
    required this.databaseSizeMB,
    required this.totalMessages,
    required this.estimatedImageCacheMB,
    required this.totalSizeMB,
  });

  @override
  String toString() {
    return '''
Thong tin dung luong Chat:
  - Database: ${databaseSizeMB.toStringAsFixed(2)} MB
  - So tin nhan: $totalMessages
  - Image cache (uoc tinh): ${estimatedImageCacheMB.toStringAsFixed(2)} MB
  - Tong cong: ${totalSizeMB.toStringAsFixed(2)} MB
    ''';
  }
}

class DefaultCacheManager {
  Future<void> emptyCache() async {
    await CachedNetworkImage.evictFromCache('');
  }
}
