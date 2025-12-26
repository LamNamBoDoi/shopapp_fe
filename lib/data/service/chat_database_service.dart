import 'dart:io';
import 'package:get/get_state_manager/src/rx_flutter/rx_disposable.dart';
import 'package:path/path.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:sqflite/sqflite.dart';

class ChatDatabaseService extends GetxService {
  static Database? _database;

  static const String DB_NAME = 'chat_database.db';
  static const int DB_VERSION = 1;

  static const String TABLE_MESSAGES = 'messages';
  static const String TABLE_ROOMS = 'chat_rooms';

  static const String COL_ID = 'id';
  static const String COL_CHAT_ROOM_ID = 'chat_room_id';
  static const String COL_SENDER_ID = 'sender_id';
  static const String COL_RECEIVER_ID = 'receiver_id';
  static const String COL_SENDER_TYPE = 'sender_type';
  static const String COL_MESSAGE = 'message';
  static const String COL_MESSAGE_TYPE = 'message_type';
  static const String COL_IS_READ = 'is_read';
  static const String COL_CREATED_AT = 'created_at';
  static const String COL_UPDATED_AT = 'updated_at';
  static const String COL_VIDEO_THUMBNAIL = 'video_thumbnail';
  static const String COL_IS_E2EE = 'is_e2ee';
  static const String COL_ENCRYPTED_MESSAGE = 'encrypted_message';
  static const String COL_ENCRYPTED_PREVIEW = 'encrypted_preview';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DB_NAME);

    return await openDatabase(
      path,
      version: DB_VERSION,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $TABLE_MESSAGES (
        $COL_ID INTEGER PRIMARY KEY,
        $COL_CHAT_ROOM_ID INTEGER NOT NULL,
        $COL_SENDER_ID INTEGER NOT NULL,
        $COL_RECEIVER_ID INTEGER NOT NULL,
        $COL_SENDER_TYPE TEXT NOT NULL,
        $COL_MESSAGE TEXT,
        $COL_MESSAGE_TYPE TEXT NOT NULL,
        $COL_IS_READ INTEGER DEFAULT 0,
        $COL_CREATED_AT TEXT NOT NULL,
        $COL_UPDATED_AT TEXT,
        $COL_VIDEO_THUMBNAIL TEXT,
        $COL_IS_E2EE INTEGER DEFAULT 0,
        $COL_ENCRYPTED_MESSAGE TEXT,
        $COL_ENCRYPTED_PREVIEW TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_chat_room_id 
      ON $TABLE_MESSAGES($COL_CHAT_ROOM_ID)
    ''');

    await db.execute('''
      CREATE INDEX idx_created_at 
      ON $TABLE_MESSAGES($COL_CREATED_AT)
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Example: Add new column in version 2
      // await db.execute('ALTER TABLE $TABLE_MESSAGES ADD COLUMN new_column TEXT');
    }
  }

  Future<int> insertMessage(ChatMessage message) async {
    final db = await database;

    try {
      return await db.insert(
        TABLE_MESSAGES,
        _messageToMap(message),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      print('Error inserting message: $e');
      return -1;
    }
  }

  Future<void> insertMessages(List<ChatMessage> messages) async {
    final db = await database;
    final batch = db.batch();

    for (var message in messages) {
      batch.insert(
        TABLE_MESSAGES,
        _messageToMap(message),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    try {
      await batch.commit(noResult: true);
    } catch (e) {
      print('Error batch inserting messages: $e');
    }
  }

  Future<List<ChatMessage>> getMessages({
    required int roomId,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await database;

    try {
      final List<Map<String, dynamic>> maps = await db.query(
        TABLE_MESSAGES,
        where: '$COL_CHAT_ROOM_ID = ?',
        whereArgs: [roomId],
        orderBy: '$COL_CREATED_AT DESC',
        limit: limit,
        offset: offset,
      );

      return maps.map((map) => _mapToMessage(map)).toList();
    } catch (e) {
      print('Error getting messages: $e');
      return [];
    }
  }

  Future<ChatMessage?> getLatestMessage(int roomId) async {
    final db = await database;

    try {
      final List<Map<String, dynamic>> maps = await db.query(
        TABLE_MESSAGES,
        where: '$COL_CHAT_ROOM_ID = ?',
        whereArgs: [roomId],
        orderBy: '$COL_CREATED_AT DESC',
        limit: 1,
      );

      if (maps.isNotEmpty) {
        return _mapToMessage(maps.first);
      }
    } catch (e) {
      print('Error getting latest message: $e');
    }
    return null;
  }

  Future<int> markMessageAsRead(int messageId) async {
    final db = await database;

    try {
      return await db.update(
        TABLE_MESSAGES,
        {COL_IS_READ: 1},
        where: '$COL_ID = ?',
        whereArgs: [messageId],
      );
    } catch (e) {
      print('Error marking message as read: $e');
      return 0;
    }
  }

  Future<int> deleteOldMessages({int daysToKeep = 30}) async {
    final db = await database;
    final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));

    try {
      return await db.delete(
        TABLE_MESSAGES,
        where: '$COL_CREATED_AT < ?',
        whereArgs: [cutoffDate.toIso8601String()],
      );
    } catch (e) {
      print('Error deleting old messages: $e');
      return 0;
    }
  }

  Future<int> deleteRoomMessages(int roomId) async {
    final db = await database;

    try {
      return await db.delete(
        TABLE_MESSAGES,
        where: '$COL_CHAT_ROOM_ID = ?',
        whereArgs: [roomId],
      );
    } catch (e) {
      print('Error deleting room messages: $e');
      return 0;
    }
  }

  Future<int> getMessageCount({int? roomId}) async {
    final db = await database;

    try {
      final result = await db.rawQuery(
        roomId != null
            ? 'SELECT COUNT(*) as count FROM $TABLE_MESSAGES WHERE $COL_CHAT_ROOM_ID = ?'
            : 'SELECT COUNT(*) as count FROM $TABLE_MESSAGES',
        roomId != null ? [roomId] : null,
      );

      return Sqflite.firstIntValue(result) ?? 0;
    } catch (e) {
      print('Error getting message count: $e');
      return 0;
    }
  }

  Future<double> getDatabaseSize() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DB_NAME);

    try {
      final file = await File(path).stat();
      return file.size / (1024 * 1024);
    } catch (e) {
      print('Error getting database size: $e');
      return 0;
    }
  }

  Map<String, dynamic> _messageToMap(ChatMessage message) {
    return {
      COL_ID: message.id,
      COL_CHAT_ROOM_ID: message.chatRoomId,
      COL_SENDER_ID: message.senderId,
      COL_RECEIVER_ID: message.receiverId,
      COL_SENDER_TYPE: message.senderType,
      COL_MESSAGE: message.message,
      COL_MESSAGE_TYPE: message.messageType,
      COL_IS_READ: message.isRead == true ? 1 : 0,
      COL_CREATED_AT: message.createdAt?.toIso8601String() ??
          DateTime.now().toIso8601String(),
      COL_UPDATED_AT: message.updatedAt?.toIso8601String(),
      COL_VIDEO_THUMBNAIL: message.videoThumbnail,
      COL_IS_E2EE: message.isE2ee == true ? 1 : 0,
      COL_ENCRYPTED_MESSAGE: message.encryptedMessage,
      COL_ENCRYPTED_PREVIEW: message.encryptedPreview,
    };
  }

  ChatMessage _mapToMessage(Map<String, dynamic> map) {
    return ChatMessage(
      id: map[COL_ID] as int?,
      chatRoomId: map[COL_CHAT_ROOM_ID] as int,
      senderId: map[COL_SENDER_ID] as int,
      receiverId: map[COL_RECEIVER_ID] as int,
      senderType: map[COL_SENDER_TYPE] as String,
      message: map[COL_MESSAGE] as String?,
      messageType: map[COL_MESSAGE_TYPE] as String,
      isRead: (map[COL_IS_READ] as int) == 1,
      createdAt: map[COL_CREATED_AT] != null
          ? DateTime.parse(map[COL_CREATED_AT] as String)
          : null,
      updatedAt: map[COL_UPDATED_AT] != null
          ? DateTime.parse(map[COL_UPDATED_AT] as String)
          : null,
      videoThumbnail: map[COL_VIDEO_THUMBNAIL] as String?,
      isE2ee: (map[COL_IS_E2EE] as int?) == 1,
      encryptedMessage: map[COL_ENCRYPTED_MESSAGE] as String?,
      encryptedPreview: map[COL_ENCRYPTED_PREVIEW] as String?,
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete(TABLE_MESSAGES);
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }

  Future<void> deleteDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DB_NAME);
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}
