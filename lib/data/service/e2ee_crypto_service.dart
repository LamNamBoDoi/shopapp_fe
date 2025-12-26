import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';

class E2EECryptoService extends GetxService {
  final FlutterSecureStorage _secureStorage;
  final X25519 _algorithm = X25519();
  final AesGcm _cipher = AesGcm.with256bits();
  SimpleKeyPair? _keyPair;

  // ✅ Cache for decrypted messages to avoid re-decryption
  final Map<String, String> _decryptionCache = {};

  // ✅ Cache for conversation keys to avoid re-derivation
  final Map<String, SecretKey> _conversationKeyCache = {};

  E2EECryptoService({required FlutterSecureStorage secureStorage})
      : _secureStorage = secureStorage;

  // tạo hoặc load key pair
  Future<void> initializeKeys() async {
    try {
      final privateKeyStr = await _secureStorage.read(key: 'e2ee_private_key');
      final publicKeyStr = await _secureStorage.read(key: 'e2ee_public_key');

      if (privateKeyStr != null && publicKeyStr != null) {
        final privateKeyBytes = base64Decode(privateKeyStr);
        final publicKeyBytes = base64Decode(publicKeyStr);

        _keyPair = SimpleKeyPairData(
          privateKeyBytes,
          publicKey: SimplePublicKey(publicKeyBytes, type: KeyPairType.x25519),
          type: KeyPairType.x25519,
        );

        print('✅ E2EE keys restored from storage');
        print('🔑 [FLUTTER] Public Key (Base64): $publicKeyStr');
        print('🔑 [FLUTTER] Public Key Length: ${publicKeyBytes.length} bytes');
        print('🔐 [FLUTTER] Private Key (Base64): $privateKeyStr');
        print(
            '🔐 [FLUTTER] Private Key Length: ${privateKeyBytes.length} bytes');
      } else {
        _keyPair = await _algorithm.newKeyPair();
        final privateKeyBytes = await _keyPair!.extractPrivateKeyBytes();
        final publicKey = await _keyPair!.extractPublicKey();
        final publicKeyBytes = publicKey.bytes;

        await _secureStorage.write(
            key: 'e2ee_private_key', value: base64Encode(privateKeyBytes));
        await _secureStorage.write(
            key: 'e2ee_public_key', value: base64Encode(publicKeyBytes));

        print('✅ E2EE keys generated and saved to secure storage.');
        print(
            '🔑 [FLUTTER] Public Key (Base64): ${base64Encode(publicKeyBytes)}');
        print('🔑 [FLUTTER] Public Key Length: ${publicKeyBytes.length} bytes');
        print(
            '🔐 [FLUTTER] Private Key (Base64): ${base64Encode(privateKeyBytes)}');
        print(
            '🔐 [FLUTTER] Private Key Length: ${privateKeyBytes.length} bytes');
      }
    } catch (e) {
      print('❌ E2EE initialization failed: $e');
    }
  }

  // get public key để gửi lên server
  Future<String?> getPublicKey() async {
    try {
      if (_keyPair == null) {
        await initializeKeys();
      }
      final publicKey = await _keyPair!.extractPublicKey();
      return base64Encode(publicKey.bytes);
    } catch (e) {
      print('❌ Failed to get public key: $e');
      return null;
    }
  }

  // mã hóa tin nhắn
  Future<Map<String, dynamic>> encryptMessage({
    required String message,
    required String recipientPublicKey,
    required String conversationId,
  }) async {
    // tạo conversation key (ecdh)
    final conversationKey =
        await _deriveConversationKey(recipientPublicKey, conversationId);

    // 🔍 DEBUG: Log conversation key for comparison with Web Admin
    final conversationKeyBytes = await conversationKey.extractBytes();
    print(
        '🔐 [FLUTTER ENCRYPT] Conversation Key: ${base64Encode(conversationKeyBytes)}');
    print('🔐 [FLUTTER ENCRYPT] For conversation: $conversationId');

    // mã hóa message bằng AES-256-GCM
    final messageBytes = utf8.encode(message);
    final nonce = _cipher.newNonce();

    // ✅ FIX: Use the same nonce for both message and preview
    final secretBox = await _cipher.encrypt(
      messageBytes,
      secretKey: conversationKey,
      nonce: nonce,
    );

    // tạo search tokens
    final searchTokens = await _generateSearchTokens(message, conversationKey);

    // tạo encrypted preview (first 50 chars)
    final preview = message.length > 50 ? message.substring(0, 50) : message;
    final previewBytes = utf8.encode(preview);
    final previewBox = await _cipher.encrypt(
      previewBytes,
      secretKey: conversationKey,
      nonce: nonce,
    );

    // 🔍 DEBUG: Log encrypted message details
    final encryptedBytes =
        secretBox.nonce + secretBox.cipherText + secretBox.mac.bytes;
    print('🔐 [FLUTTER ENCRYPT] Nonce length: ${secretBox.nonce.length} bytes');
    print(
        '🔐 [FLUTTER ENCRYPT] CipherText length: ${secretBox.cipherText.length} bytes');
    print(
        '🔐 [FLUTTER ENCRYPT] MAC length: ${secretBox.mac.bytes.length} bytes');
    print(
        '🔐 [FLUTTER ENCRYPT] Total encrypted length: ${encryptedBytes.length} bytes');
    print(
        '🔐 [FLUTTER ENCRYPT] Encrypted message (base64): ${base64Encode(encryptedBytes)}');

    return {
      'encryptedMessage': base64Encode(encryptedBytes),
      'encryptedPreview': base64Encode(
        previewBox.nonce + previewBox.cipherText + previewBox.mac.bytes,
      ),
      'searchTokens': searchTokens,
    };
  }

  Future<String> decryptMessage({
    required String encryptedMessage,
    required String senderPublicKey,
    required String conversationId,
  }) async {
    try {
      // ✅ OPTIMIZATION: Kiểm tra cache trước
      if (_decryptionCache.containsKey(encryptedMessage)) {
        print('🚀 Using cached decryption for message');
        return _decryptionCache[encryptedMessage]!;
      }

      // 1. Tạo conversation key
      final conversationKey = await _deriveConversationKey(
        senderPublicKey,
        conversationId,
      );

      // 2. Decode encrypted data
      final encryptedBytes = base64Decode(encryptedMessage);

      // Extract nonce (12 bytes), ciphertext, and MAC (16 bytes)
      final nonce = encryptedBytes.sublist(0, 12);
      final mac = Mac(encryptedBytes.sublist(encryptedBytes.length - 16));
      final cipherText = encryptedBytes.sublist(12, encryptedBytes.length - 16);

      // 3. Decrypt
      final secretBox = SecretBox(cipherText, nonce: nonce, mac: mac);

      final decryptedBytes = await _cipher.decrypt(
        secretBox,
        secretKey: conversationKey,
      );

      final decryptedMessage = utf8.decode(decryptedBytes);

      // ✅ Lưu vào cache
      _decryptionCache[encryptedMessage] = decryptedMessage;
      print('🔓 Message decrypted successfully and cached');

      return decryptedMessage;
    } catch (e) {
      print('❌ Decryption failed: $e');
      return '[Failed to decrypt message]';
    }
  }

  Future<SecretKey> _deriveConversationKey(
      String otherPublicKey, String conversationId) async {
    try {
      // ✅ OPTIMIZATION: Kiểm tra cache trước
      if (_conversationKeyCache.containsKey(conversationId)) {
        print('🚀 [FLUTTER] Using cached conversation key for $conversationId');
        return _conversationKeyCache[conversationId]!;
      }

      // ✅ Ensure keys are initialized
      if (_keyPair == null) {
        print('⚠️ KeyPair is null, initializing keys...');
        await initializeKeys();

        if (_keyPair == null) {
          throw Exception('Failed to initialize E2EE keys');
        }
      }

      // parse public key
      final otherPublicKeyBytes = base64Decode(otherPublicKey);
      final otherKey =
          SimplePublicKey(otherPublicKeyBytes, type: KeyPairType.x25519);

      print('🔐 [FLUTTER] Starting key derivation for $conversationId');
      print('🔑 [FLUTTER] Other User Public Key (Base64): $otherPublicKey');
      print(
          '🔑 [FLUTTER] Other User Public Key Length: ${otherPublicKeyBytes.length} bytes');

      // ECDH
      final sharedSecret = await _algorithm.sharedSecretKey(
          keyPair: _keyPair!, remotePublicKey: otherKey);

      final sharedSecretBytes = await sharedSecret.extractBytes();
      print(
          '🔐 [FLUTTER] ECDH Shared Secret (Base64): ${base64Encode(sharedSecretBytes)}');
      print(
          '🔐 [FLUTTER] Shared Secret Length: ${sharedSecretBytes.length} bytes');

      // hkdf để tạo conversation key
      final hkdf = Hkdf(
        hmac: Hmac.sha256(),
        outputLength: 32,
      );

      final conversationKey = await hkdf.deriveKey(
          secretKey: sharedSecret, nonce: utf8.encode(conversationId));

      final conversationKeyBytes = await conversationKey.extractBytes();
      print(
          '🔑 [FLUTTER] Conversation Key (Base64): ${base64Encode(conversationKeyBytes)}');
      print(
          '🔑 [FLUTTER] Conversation Key Length: ${conversationKeyBytes.length} bytes');
      print(
          '✅ [FLUTTER] Derived conversation key for $conversationId using ECDH + HKDF');

      // Store conversation key in SecureStorage for recovery
      await _secureStorage.write(
        key: 'conv_key_$conversationId',
        value: base64Encode(conversationKeyBytes),
      );
      print('💾 [FLUTTER] Stored conversation key in SecureStorage');

      // ✅ Lưu vào cache
      _conversationKeyCache[conversationId] = conversationKey;

      return conversationKey;
    } catch (e) {
      print('❌ Failed to derive conversation key: $e');
      rethrow;
    }
  }

  Future<List<String>> _generateSearchTokens(
    String message,
    SecretKey conversationKey,
  ) async {
    try {
      final words = message.toLowerCase().split(RegExp(r'\s+'));
      final uniqueWords = words.toSet().toList();

      final tokens = <String>[];
      final keyBytes = await conversationKey.extractBytes();

      for (final word in uniqueWords) {
        if (word.length >= 3) {
          // Only words >= 3 chars
          // HMAC-SHA256
          final hmac = crypto.Hmac(crypto.sha256, keyBytes);
          final digest = hmac.convert(utf8.encode(word));
          tokens.add(base64Encode(digest.bytes));
        }
      }
      return tokens;
    } catch (e) {
      print('❌ Failed to generate search tokens: $e');
      return [];
    }
  }

  /// Get conversation key for backup (without password encryption)
  /// Used by Flutter app to backup keys to server
  Future<String?> getConversationKeyForBackup({
    required String conversationId,
    required String recipientPublicKey,
  }) async {
    try {
      // First, ensure the conversation key exists
      await _deriveConversationKey(recipientPublicKey, conversationId);

      // Get conversation key from storage
      final conversationKeyStr = await _secureStorage.read(
        key: 'conv_key_$conversationId',
      );

      if (conversationKeyStr == null) {
        print('⚠️ Conversation key not found for $conversationId');
        return null;
      }

      // Return base64 encoded key (no password encryption for Flutter)
      return conversationKeyStr;
    } catch (e) {
      print('❌ Failed to get conversation key for backup: $e');
      return null;
    }
  }

  Future<String> backupConversationKey({
    required String conversationId,
    required String userPassword,
  }) async {
    try {
      // Get conversation key từ storage
      final conversationKeyStr = await _secureStorage.read(
        key: 'conv_key_$conversationId',
      );

      if (conversationKeyStr == null) {
        throw Exception('Conversation key not found');
      }

      // Encrypt conversation key bằng password
      final passwordKey = await _deriveKeyFromPassword(userPassword);
      final conversationKeyBytes = base64Decode(conversationKeyStr);

      final nonce = _cipher.newNonce();
      final secretBox = await _cipher.encrypt(
        conversationKeyBytes,
        secretKey: passwordKey,
        nonce: nonce,
      );

      return base64Encode(
        secretBox.nonce + secretBox.cipherText + secretBox.mac.bytes,
      );
    } catch (e) {
      print('❌ Backup failed: $e');
      rethrow;
    }
  }

  /// Restore conversation key
  Future<void> restoreConversationKey({
    required String conversationId,
    required String encryptedKey,
    required String userPassword,
  }) async {
    try {
      // Derive key from password
      final passwordKey = await _deriveKeyFromPassword(userPassword);

      // Decrypt
      final encryptedBytes = base64Decode(encryptedKey);
      final nonce = encryptedBytes.sublist(0, 12);
      final mac = Mac(encryptedBytes.sublist(encryptedBytes.length - 16));
      final cipherText = encryptedBytes.sublist(12, encryptedBytes.length - 16);

      final secretBox = SecretBox(cipherText, nonce: nonce, mac: mac);
      final conversationKeyBytes = await _cipher.decrypt(
        secretBox,
        secretKey: passwordKey,
      );

      // Save conversation key
      await _secureStorage.write(
        key: 'conv_key_$conversationId',
        value: base64Encode(conversationKeyBytes),
      );

      print('✅ Conversation key restored');
    } catch (e) {
      print('❌ Restore failed: $e');
      rethrow;
    }
  }

  Future<SecretKey> _deriveKeyFromPassword(String password) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac(Sha256()),
      iterations: 100000,
      bits: 256,
    );

    return await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: utf8.encode('e2ee_salt'),
    );
  }

  /// Generate safety number
  Future<String> generateSafetyNumber(String otherPublicKey) async {
    try {
      final myPublicKey = await getPublicKey();
      if (myPublicKey == null) return '';

      final combined = myPublicKey + otherPublicKey;
      final hash = crypto.sha256.convert(utf8.encode(combined));

      // Format: 12345 67890 12345 67890
      final hashStr = hash.toString().substring(0, 20);
      return '${hashStr.substring(0, 5)} ${hashStr.substring(5, 10)} '
          '${hashStr.substring(10, 15)} ${hashStr.substring(15, 20)}';
    } catch (e) {
      print('❌ Failed to generate safety number: $e');
      return '';
    }
  }

  /// Clear all keys
  Future<void> clearKeys() async {
    await _secureStorage.deleteAll();
    _keyPair = null;
    _decryptionCache.clear(); // ✅ Clear cache khi logout
    _conversationKeyCache.clear(); // ✅ Clear conversation key cache
    print('✅ All keys cleared');
  }
}
