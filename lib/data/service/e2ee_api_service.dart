import 'dart:convert';

import 'package:get/get.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/api/api_client.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/data/repository/websocket_repo.dart';
import 'package:shopapp_v1/data/service/e2ee_crypto_service.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class E2eeApiService extends GetxService {
  final E2EECryptoService _cryptoService = Get.find();
  final ApiClient apiClient;

  E2eeApiService({required this.apiClient});

  Future<bool> registerPublicKey() async {
    try {
      // get public key
      final publicKey = await _cryptoService.getPublicKey();
      if (publicKey == null) {
        print('❌ No public key found');
        return false;
      }

      final response = await apiClient.postData(
          AppConstants.POST_PUBLIC_KEY,
          jsonEncode({
            'publicKey': publicKey,
          }),
          null);

      if (response.statusCode == 200) {
        print('✅ Public key registered successfully');
        return true;
      } else {
        print('❌ Failed to register public key: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ E2EE API registration failed: $e');
      return false;
    }
  }

  // Get admin's public key
  Future<String?> getAdminPublicKey(int adminId) async {
    try {
      final response =
          await apiClient.getData("${AppConstants.GET_PUBLIC_KEY}/$adminId");

      if (response.statusCode == 200) {
        final data = response.body;
        if (data['e2eeEnabled'] == true) {
          return data['publicKey'];
        }
      }
    } catch (e) {
      print('❌ E2EE API get admin public key failed: $e');
      return null;
    }
  }

  // backup conversation key
  Future<bool> backupConversationKey({
    required String conversationId,
    required String userPassword,
  }) async {
    try {
      // Encrypt key with password
      final encryptedKey = await _cryptoService.backupConversationKey(
        conversationId: conversationId,
        userPassword: userPassword,
      );

      final response = await apiClient.postData(
          AppConstants.BACKUP_CONVERSATION_KEY,
          jsonEncode({
            'conversationId': conversationId,
            'encryptedKey': encryptedKey,
          }),
          null);
      return response.statusCode == 200;
    } catch (e) {
      print('❌ E2EE API backup conversation key failed: $e');
      return false;
    }
  }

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
        message: null, // No plaintext
        messageType: messageType,
        isRead: false,
        isE2ee: true,
        encryptedMessage: encrypted['encryptedMessage'],
        searchTokens: encrypted['searchTokens'],
        encryptedPreview: encrypted['encryptedPreview'],
      );

      // 3. Backup conversation key to server (for cross-device support)
      // Note: Flutter doesn't use password-based encryption like Web Admin
      // The key is stored in plaintext on server but protected by authentication
      try {
        final conversationKey =
            await _cryptoService.getConversationKeyForBackup(
          conversationId: 'room_$roomId',
          recipientPublicKey: recipientPublicKey,
        );

        if (conversationKey != null) {
          final response = await apiClient.postData(
            AppConstants.BACKUP_CONVERSATION_KEY,
            jsonEncode({
              'conversationId': 'room_$roomId',
              'encryptedKey': conversationKey, // Base64 encoded key
            }),
            null,
          );

          if (response.statusCode == 200) {
            print('✅ Conversation key backed up to server');
          }
        }
      } catch (e) {
        print('⚠️ Failed to backup conversation key: $e');
        // Don't fail the message send if backup fails
      }

      // 4. Send via WebSocket
      websocketRepo.sendMessage(roomId, encryptedChatMessage);

      print('✅ Encrypted message sent via WebSocket');
    } catch (e) {
      print('❌ Error sending encrypted message: $e');
      rethrow;
    }
  }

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

  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      print('🔐 Step 1: Preparing password change...');

      final prepareResponse = await apiClient.postData(
        AppConstants.PREPARE_PASSWORD_CHANGE,
        jsonEncode({
          'oldPassword': oldPassword,
          'newPassword': newPassword,
        }),
        null,
      );

      if (prepareResponse.statusCode != 200) {
        print(
            '❌ Failed to prepare password change: ${prepareResponse.statusText}');
        return false;
      }

      // Get encrypted backups from response
      final backupsData =
          prepareResponse.body['backups'] as Map<String, dynamic>;
      final backupsCount = prepareResponse.body['count'] as int;

      print('📝 Found $backupsCount conversation key backups to re-encrypt');

      if (backupsData.isEmpty) {
        print(
            '⚠️ No conversation keys to re-encrypt, proceeding with password change');
      }

      // STEP 2: Re-encrypt all keys with new password
      Map<String, String> reEncryptedBackups = {};

      for (var entry in backupsData.entries) {
        try {
          final conversationId = entry.key;
          final oldBackup = entry.value as String;

          // Restore with old password
          await _cryptoService.restoreConversationKey(
            conversationId: conversationId,
            encryptedKey: oldBackup,
            userPassword: oldPassword,
          );

          // Backup with new password
          final newBackup = await _cryptoService.backupConversationKey(
            conversationId: conversationId,
            userPassword: newPassword,
          );

          reEncryptedBackups[conversationId] = newBackup;
          print('✅ Re-encrypted key for: $conversationId');
        } catch (e) {
          print('⚠️ Failed to re-encrypt key for ${entry.key}: $e');
          // Continue với conversations khác
        }
      }

      print(
          '🔐 Step 2: Completing password change with ${reEncryptedBackups.length} re-encrypted keys...');

      // STEP 3: Complete - Send re-encrypted backups to server
      final completeResponse = await apiClient.postData(
        AppConstants.COMPLETE_PASSWORD_CHANGE,
        jsonEncode({
          'newPassword': newPassword,
          'reEncryptedBackups': reEncryptedBackups,
        }),
        null,
      );

      if (completeResponse.statusCode == 200) {
        final keysUpdated = completeResponse.body['keysUpdated'] ?? 0;
        print('✅ Password changed successfully! $keysUpdated keys updated');
        return true;
      } else {
        print(
            '❌ Failed to complete password change: ${completeResponse.statusText}');
        return false;
      }
    } catch (e) {
      print('❌ Error changing password: $e');
      return false;
    }
  }

  /// Get all conversation IDs for current user (helper method)
  Future<List<String>> getAllConversationIds() async {
    try {
      final response = await apiClient.getData(
        AppConstants.GET_CONVERSATIONS, // Hoặc '/api/conversations'
      );

      if (response.statusCode == 200) {
        final conversations = response.body['payload'] as List;
        return conversations
            .map((conv) => 'room_${conv['id']}')
            .cast<String>()
            .toList();
      }

      return [];
    } catch (e) {
      print('❌ Error getting conversation IDs: $e');
      return [];
    }
  }
}
