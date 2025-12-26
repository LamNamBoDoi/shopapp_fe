import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
import 'package:video_player/video_player.dart';
import 'package:shopapp_v1/controller/chat_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/data/model/body/chat_room.dart';
import 'package:shopapp_v1/data/repository/websocket_repo.dart';
import 'package:shopapp_v1/data/service/chat_database_service.dart';
import 'package:shopapp_v1/screen/chat/widget/message_bubble_widget.dart';
import 'package:shopapp_v1/screen/chat/widget/state_admin_widget.dart';
import 'package:shopapp_v1/view/custom_appbar.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final int currentUserId = Get.find<UserController>().userCurrent.id ?? 0;
  final int adminId = 3;
  static const int maxImages = 10;

  int? chatRoomId;
  late final ChatController chatController;
  late final WebsocketRepo websocketRepo;
  late final ChatDatabaseService dbService;
  late final E2eeApiService e2eeApiService;

  List<File> selectedImages = [];
  File? selectedVideo;
  VideoPlayerController? _videoPreviewController;

  bool isSendingImages = false;
  bool isSendingVideo = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    chatController = Get.find<ChatController>();
    websocketRepo = Get.find<WebsocketRepo>();
    dbService = Get.find<ChatDatabaseService>();
    e2eeApiService = Get.find<E2eeApiService>();
    _initChatRoomAndConnect();
    _setupScrollListener();
  }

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
        // 1. Load từ database trước (instant UX)
        await _loadFromDatabase();

        // 2. Setup WebSocket
        websocketRepo.onConnected = () {
          websocketRepo.subscribeToRoom(chatRoomId!);
          websocketRepo.joinRoom(chatRoomId!, currentUserId);
        };

        websocketRepo.onMessageReceived = (ChatMessage message) async {
          try {
            if (message.isE2ee == true) {
              await _handleE2EEMessage(message);
            } else {
              _handlePlaintextMessage(message);
            }
          } catch (e, stackTrace) {
            print('❌ Error adding message: $e');
            print('Stack trace: $stackTrace');
          }

          _scrollToBottom();
          print('📜 [WEBSOCKET] Scrolled to bottom');
        };

        websocketRepo.connect();

        // 3. Fetch từ server (background sync)
        await _loadFromServer();

        setState(() {
          _isInitialized = true;
        });

        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (e) {
      print('Lỗi lấy room chat: $e');
    }
  }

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

  Future<void> _loadFromDatabase() async {
    if (chatRoomId == null) return;

    // Chỉ load từ database khi chưa có messages (lần đầu mở chat)
    if (chatController.messages.isNotEmpty) {
      print('Messages already loaded, skipping database load');
      return;
    }

    final cachedMessages = await dbService.getMessages(
      roomId: chatRoomId!,
      limit: 30,
    );

    if (cachedMessages.isNotEmpty) {
      print('Loaded ${cachedMessages.length} messages from cache');
      chatController.messages.addAll(cachedMessages);
      chatController.update();
    }
  }

  Future<void> _loadFromServer() async {
    if (chatRoomId == null) return;

    try {
      // Lưu messages hiện tại
      final currentMessages = List<ChatMessage>.from(chatController.messages);

      await chatController.getChatHistory(chatRoomId!);

      // Merge: Giữ messages cũ, chỉ thêm messages mới
      final newMessages = chatController.messages;
      final mergedMessages = <ChatMessage>[];
      final seenIds = <int?>{};

      // Thêm messages hiện tại trước
      for (var msg in currentMessages) {
        if (msg.id != null && !seenIds.contains(msg.id)) {
          mergedMessages.add(msg);
          seenIds.add(msg.id);
        }
      }

      // Thêm messages mới từ server
      for (var msg in newMessages) {
        if (msg.id != null && !seenIds.contains(msg.id)) {
          mergedMessages.add(msg);
          seenIds.add(msg.id);
        }
      }

      // Cập nhật lại messages
      chatController.messages.clear();
      chatController.messages.addAll(mergedMessages);
      chatController.update();

      // Save to database for offline access
      await dbService.insertMessages(mergedMessages);

      print('Synced ${mergedMessages.length} messages (merged)');
    } catch (e) {
      print('Error loading from server: $e');
      // App vẫn hoạt động với cached data
    }
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      // Trigger load more khi scroll gần đến đầu list (tin nhắn cũ)
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        _loadMoreMessages();
      }
    });
  }

  Future<void> _loadMoreMessages() async {
    if (chatRoomId == null) return;
    if (chatController.isLoadingMore) return;
    if (!chatController.hasMoreMessages) return;

    print('📥 Loading more messages...');
    await chatController.loadMoreMessages(chatRoomId!);
  }

  @override
  void dispose() {
    if (chatRoomId != null) {
      websocketRepo.leaveRoom(chatRoomId!, currentUserId);
    }
    websocketRepo.disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    _videoPreviewController?.dispose();
    super.dispose();
  }

  void _sendMessage({String? messageText, String messageType = 'TEXT'}) async {
    final text = (messageText ?? _messageController.text).trim();
    if ((text.isEmpty && messageType == 'TEXT') || chatRoomId == null) return;
    _messageController.clear();
    FocusScope.of(context).unfocus();

    try {
      // 🔐 Check if E2EE enabled and message is TEXT
      if (chatController.isE2eeEnabled.value && messageType == 'TEXT') {
        // Send encrypted message
        print('🔐 Sending encrypted message...');

        if (chatController.adminPublicKey == null) {
          _showSnackbar('E2EE not ready');
          return;
        }

        await e2eeApiService.sendEncryptedMessageViaWebSocket(
          roomId: chatRoomId!,
          receiverId: adminId,
          plainMessage: text,
          recipientPublicKey: chatController.adminPublicKey!,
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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _takePhoto() async {
    if (selectedImages.length >= maxImages) {
      _showMaxImagesSnackbar();
      return;
    }

    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 1440,
    );

    if (picked != null) {
      setState(() {
        selectedImages.add(File(picked.path));
      });
    }
  }

  Future<void> _pickImagesFromGallery() async {
    final picker = ImagePicker();
    final List<XFile> pickedFiles = await picker.pickMultiImage(
      imageQuality: 80,
      maxWidth: 1440,
    );

    if (pickedFiles.isNotEmpty) {
      if (selectedImages.length + pickedFiles.length > maxImages) {
        _showMaxImagesSnackbar();
        return;
      }

      setState(() {
        selectedImages.addAll(pickedFiles.map((x) => File(x.path)).toList());
      });
    }
  }

  // --- LOGIC CHỌN VIDEO ---
  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickVideo(source: ImageSource.gallery);

    if (picked != null) {
      // Xóa video cũ nếu có
      _videoPreviewController?.dispose();
      final videoFile = File(picked.path);
      // Khởi tạo video player để preview
      final controller = VideoPlayerController.file(videoFile);

      try {
        await controller.initialize();
        setState(() {
          selectedVideo = videoFile;
          _videoPreviewController = controller;
        });
      } catch (e) {
        print('Lỗi khởi tạo video preview: $e');
        _showSnackbar('Không thể tải video');
      }
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  _buildAttachmentOption(
                    icon: Icons.camera_alt_rounded,
                    label: 'Chụp ảnh',
                    color: const Color(0xFF3B82F6),
                    onTap: () async {
                      Navigator.of(context).pop();
                      await _takePhoto();
                    },
                  ),
                  _buildAttachmentOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Thư viện ảnh',
                    subtitle: 'Chọn nhiều ảnh cùng lúc',
                    color: const Color(0xFF10B981),
                    onTap: () {
                      Navigator.of(context).pop();
                      _pickImagesFromGallery();
                    },
                  ),
                  _buildAttachmentOption(
                    icon: Icons.videocam_rounded,
                    label: 'Chọn video',
                    subtitle: 'Xem trước trước khi gửi',
                    color: const Color(0xFFF59E0B),
                    onTap: () async {
                      Navigator.of(context).pop();
                      await _pickVideo();
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAttachmentOption({
    required IconData icon,
    required String label,
    String? subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
              ),
            )
          : null,
    );
  }

  // --- LOGIC GỬI ẢNH ---
  Future<void> _sendSelectedImages() async {
    if (chatRoomId == null || selectedImages.isEmpty || isSendingImages) return;

    setState(() {
      isSendingImages = true;
    });

    final images = List<File>.from(selectedImages);
    setState(() {
      selectedImages.clear();
    });

    int successCount = 0;
    int failCount = 0;

    for (final file in images) {
      try {
        final url = await chatController.sendImage(chatRoomId!, file);
        if (url != null) {
          _sendMessage(messageText: url, messageType: 'IMAGE');
          successCount++;
        } else {
          failCount++;
        }
      } catch (e) {
        failCount++;
        print('Lỗi gửi ảnh: $e');
      }
    }

    setState(() {
      isSendingImages = false;
    });

    if (failCount > 0) {
      _showSnackbar('Gửi thành công $successCount/${images.length} ảnh');
    }
  }

  Future<void> _sendSelectedVideo() async {
    if (chatRoomId == null || selectedVideo == null || isSendingVideo) return;

    final File videoToSend = selectedVideo!;

    _videoPreviewController?.dispose();
    setState(() {
      selectedVideo = null;
      _videoPreviewController = null;
      isSendingVideo = true;
    });

    try {
      final url = await chatController.sendVideo(chatRoomId!, videoToSend);
      if (url != null) {
        _sendMessage(messageText: url, messageType: 'VIDEO');
      } else {
        _showSnackbar('Gửi video thất bại');
      }
    } catch (e) {
      print('Lỗi gửi video: $e');
      _showSnackbar('Gửi video thất bại');
    } finally {
      setState(() {
        isSendingVideo = false;
      });
    }
  }

  void _showMaxImagesSnackbar() {
    _showSnackbar('Bạn chỉ có thể chọn tối đa $maxImages ảnh');
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // --- GIAO DIỆN CHÍNH ---
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: customAppBar(context: context, title: 'Chat Support'),
      body: Column(
        children: [
          const StateAdminWidget(),
          Expanded(
            child: GetBuilder<ChatController>(builder: (chatCtl) {
              return Container(
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF8FAFC),
                ),
                child: !_isInitialized
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        reverse: true,
                        addAutomaticKeepAlives: true,
                        itemCount: chatCtl.messages.length +
                            (chatCtl.isLoadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          // Loading indicator at the end (top of reversed list)
                          if (index == chatCtl.messages.length) {
                            return chatCtl.isLoadingMore
                                ? Container(
                                    padding: const EdgeInsets.all(16),
                                    alignment: Alignment.center,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation(
                                              theme.colorScheme.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          'Loading more messages...',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink();
                          }

                          final message = chatCtl
                              .messages[chatCtl.messages.length - 1 - index];
                          return MessageBubbleWidget(
                              key: ValueKey(message.id ??
                                  message.createdAt?.millisecondsSinceEpoch),
                              message: message,
                              theme: theme);
                        },
                      ),
              );
            }),
          ),
          if (selectedImages.isNotEmpty) _buildImagePreview(),
          if (selectedVideo != null) _buildVideoPreview(),
          _buildMessageInput(theme),
        ],
      ),
    );
  }

  Widget _buildImagePreview() {
    return Container(
      height: 96,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Colors.grey.withOpacity(0.1), width: 1),
        ),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: selectedImages.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return GestureDetector(
              onTap: _showAttachmentOptions,
              child: Container(
                width: 72,
                height: 72,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_rounded,
                      color: Theme.of(context).primaryColor,
                      size: 26,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Thêm",
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  ],
                ),
              ),
            );
          }

          final imageIndex = index - 1;
          final file = selectedImages[imageIndex];

          return Container(
            width: 72,
            height: 72,
            margin: const EdgeInsets.only(right: 10),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      file,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedImages.removeAt(imageIndex);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoPreview() {
    return Container(
      height: 96,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Colors.grey.withOpacity(0.1), width: 1),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _showVideoPreviewDialog,
            child: Container(
              width: 96,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.black87,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_videoPreviewController != null &&
                        _videoPreviewController!.value.isInitialized)
                      VideoPlayer(_videoPreviewController!),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.black26,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.play_circle_filled,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (_videoPreviewController != null &&
                        _videoPreviewController!.value.isInitialized)
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_rounded,
                                color: Colors.white,
                                size: 10,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                _formatDuration(
                                    _videoPreviewController!.value.duration),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.videocam_rounded,
                      size: 18,
                      color: Theme.of(context).primaryColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Video đã chọn',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Nhấn để xem trước',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                if (_videoPreviewController != null &&
                    _videoPreviewController!.value.isInitialized)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${_videoPreviewController!.value.size.width.toInt()}x${_videoPreviewController!.value.size.height.toInt()}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              _videoPreviewController?.dispose();
              setState(() {
                selectedVideo = null;
                _videoPreviewController = null;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.red,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showVideoPreviewDialog() {
    if (_videoPreviewController == null ||
        !_videoPreviewController!.value.isInitialized) return;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.black,
                    size: 24,
                  ),
                ),
              ),
            ),

            // Video preview
            Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: _videoPreviewController!.value.aspectRatio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(_videoPreviewController!),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            if (_videoPreviewController!.value.isPlaying) {
                              _videoPreviewController!.pause();
                            } else {
                              _videoPreviewController!.play();
                            }
                          });
                        },
                        child: Container(
                          color: Colors.transparent,
                          child: Center(
                            child: AnimatedOpacity(
                              opacity: _videoPreviewController!.value.isPlaying
                                  ? 0.0
                                  : 1.0,
                              duration: const Duration(milliseconds: 200),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _formatDuration(
                                _videoPreviewController!.value.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  Widget _buildMessageInput(ThemeData theme) {
    if (selectedImages.isNotEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).padding.bottom + 12,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () {
                setState(() {
                  selectedImages.clear();
                });
              },
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: const Text('Hủy bỏ', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton.icon(
              onPressed: isSendingImages ? null : _sendSelectedImages,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: isSendingImages
                  ? Container(
                      width: 20,
                      height: 20,
                      padding: const EdgeInsets.all(2),
                      child: const CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.send_rounded, size: 20),
              label: Text(
                isSendingImages
                    ? 'Đang gửi...'
                    : 'Gửi ${selectedImages.length} ảnh',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    if (selectedVideo != null) {
      return Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).padding.bottom + 12,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () {
                _videoPreviewController?.dispose();
                setState(() {
                  selectedVideo = null;
                  _videoPreviewController = null;
                });
              },
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: const Text('Hủy bỏ', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton.icon(
              onPressed: isSendingVideo ? null : _sendSelectedVideo,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: isSendingVideo
                  ? Container(
                      width: 20,
                      height: 20,
                      padding: const EdgeInsets.all(2),
                      child: const CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.send_rounded, size: 20),
              label: Text(
                isSendingVideo ? 'Đang gửi...' : 'Gửi video',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Colors.grey.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: IconButton(
              onPressed: _showAttachmentOptions,
              icon: Icon(
                Icons.add_rounded,
                color: theme.colorScheme.primary,
                size: 22,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 100),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? Colors.grey[800]
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: _messageController,
                decoration: InputDecoration(
                  hintText: 'Nhập tin nhắn...',
                  hintStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                onChanged: (val) {
                  setState(() {});
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: _messageController.text.trim().isEmpty
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withOpacity(0.8),
                      ],
                    ),
              color: _messageController.text.trim().isEmpty
                  ? Colors.grey.shade300
                  : null,
              borderRadius: BorderRadius.circular(18),
              boxShadow: _messageController.text.trim().isEmpty
                  ? null
                  : [
                      BoxShadow(
                        color: theme.colorScheme.primary.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: IconButton(
              onPressed: _messageController.text.trim().isEmpty
                  ? null
                  : () => _sendMessage(),
              icon: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 18,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}
