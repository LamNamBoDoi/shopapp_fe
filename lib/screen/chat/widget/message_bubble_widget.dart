import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/controller/chat_controller.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/screen/chat/widget/video_player_widget.dart';
import 'package:shopapp_v1/screen/chat/widget/fullscreen_image_viewer.dart';
import 'package:shopapp_v1/utils/app_constants.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';

class MessageBubbleWidget extends StatefulWidget {
  const MessageBubbleWidget(
      {required this.message, required this.theme, super.key});
  final ChatMessage message;
  final ThemeData theme;

  @override
  State<MessageBubbleWidget> createState() => _MessageBubbleWidgetState();
}

class _MessageBubbleWidgetState extends State<MessageBubbleWidget>
    with AutomaticKeepAliveClientMixin {
  final userCtl = Get.find<UserController>();
  Future<String>? _decryptionFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.message.isE2ee == true &&
        widget.message.encryptedMessage != null) {
      _decryptionFuture = _decryptMessage(widget.message);
    }
  }

  @override
  void didUpdateWidget(MessageBubbleWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nếu tin nhắn thay đổi (ví dụ id khác), tính toán lại future
    if (widget.message.id != oldWidget.message.id ||
        widget.message.encryptedMessage != oldWidget.message.encryptedMessage) {
      if (widget.message.isE2ee == true &&
          widget.message.encryptedMessage != null) {
        _decryptionFuture = _decryptMessage(widget.message);
      } else {
        _decryptionFuture = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMe = _isMyMessage(widget.message);

    // Debug print (chỉ in khi build, nhưng Future thì đã được cache)
    // print('📨 Rendering Message ID: ${widget.message.id}');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    widget.theme.colorScheme.primary,
                    widget.theme.colorScheme.primary.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: widget.theme.colorScheme.primary.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                widget.message.senderType == "ADMIN"
                    ? Icons.support_agent
                    : Icons.person,
                color: Colors.white,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
          ],

          // Message bubble
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              // Bỏ padding khi là ảnh/video
              padding: (widget.message.messageType == "IMAGE" ||
                      widget.message.messageType == "VIDEO")
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              // Bỏ decoration khi là ảnh/video
              decoration: (widget.message.messageType == "IMAGE" ||
                      widget.message.messageType == "VIDEO")
                  ? null
                  : BoxDecoration(
                      gradient: isMe
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                widget.theme.colorScheme.primary,
                                widget.theme.colorScheme.primary
                                    .withOpacity(0.9),
                              ],
                            )
                          : null,
                      color: isMe ? null : widget.theme.colorScheme.surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: isMe
                            ? const Radius.circular(18)
                            : const Radius.circular(4),
                        bottomRight: isMe
                            ? const Radius.circular(4)
                            : const Radius.circular(18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isMe
                              ? widget.theme.colorScheme.primary
                                  .withOpacity(0.15)
                              : Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMessageContent(
                      widget.message, widget.theme, isMe, _decryptionFuture),
                  // Chỉ hiển thị timestamp khi KHÔNG phải ảnh/video
                  if (widget.message.messageType != "IMAGE" &&
                      widget.message.messageType != "VIDEO") ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _formatTime(
                              widget.message.createdAt ?? DateTime.now()),
                          style: widget.theme.textTheme.bodySmall?.copyWith(
                            color: isMe
                                ? Colors.white.withOpacity(0.75)
                                : widget.theme.colorScheme.onSurface
                                    .withOpacity(0.5),
                            fontSize: 10,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            (widget.message.isRead ?? false)
                                ? Icons.done_all
                                : Icons.done,
                            size: 12,
                            color: (widget.message.isRead ?? false)
                                ? const Color(0xFF60A5FA)
                                : Colors.white.withOpacity(0.75),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (isMe) ...[
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: widget.theme.colorScheme.primary.withOpacity(0.2),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: userCtl.userCurrent.thumbnail != null &&
                        userCtl.userCurrent.thumbnail != ""
                    ? Image.network(
                        "${AppConstants.BASE_URL}/images/${userCtl.userCurrent.thumbnail!}",
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                      )
                    : Image.asset(
                        'assets/images/default_avatar.png',
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Widget _buildMessageContent(ChatMessage message, ThemeData theme, bool isMe,
    Future<String>? decryptionFuture) {
  switch (message.messageType) {
    case "IMAGE":
      final imageUrl = message.message != null
          ? "${AppConstants.BASE_URL}${message.message}"
          : (message.message ?? '');
      print('Image URL: $imageUrl');

      // Tạo unique hero tag cho animation
      final heroTag =
          'image_${message.id ?? DateTime.now().millisecondsSinceEpoch}';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              // Mở fullscreen image viewer
              Get.to(
                () => FullscreenImageViewer(
                  imageUrl: imageUrl,
                  heroTag: heroTag,
                ),
                transition: Transition.fade,
                duration: const Duration(milliseconds: 300),
              );
            },
            child: Hero(
              tag: heroTag,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: Get.size.width * 0.4,
                  maxHeight: 280,
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 600,
                        memCacheHeight: 400,
                        placeholder: (context, url) => Container(
                          height: 160,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => Container(
                          height: 160,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 40,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Không thể tải ảnh',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(
                          Icons.zoom_in,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        ],
      );

    case "VIDEO":
      final videoUrl = message.message != null
          ? "${AppConstants.BASE_URL}${message.message}"
          : (message.message ?? '');
      final thumbnailUrl = message.videoThumbnail != null
          ? "${AppConstants.BASE_URL}${message.videoThumbnail}"
          : null;
      print("Thumbnail URL: $thumbnailUrl");
      return VideoPlayerWidget(
        key: ValueKey(videoUrl),
        videoUrl: videoUrl,
        isMe: isMe,
        thumbnailUrl: thumbnailUrl,
      );

    case "TEXT":
    default:
      // Nếu là E2EE message, hiển thị decrypted từ Future đã cache
      if (message.isE2ee == true && decryptionFuture != null) {
        return FutureBuilder<String>(
          future: decryptionFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: isMe ? Colors.white70 : theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '🔐 Decrypting...',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isMe
                          ? Colors.white70
                          : theme.colorScheme.onSurface.withOpacity(0.7),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              );
            }

            return Text(
              snapshot.data ?? '🔐 [Encrypted]',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isMe ? Colors.white : theme.colorScheme.onSurface,
                height: 1.4,
              ),
            );
          },
        );
      }

      // Plaintext message
      return Text(
        message.message ?? '',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: isMe ? Colors.white : theme.colorScheme.onSurface,
          height: 1.4,
        ),
      );
  }
}

Future<String> _decryptMessage(ChatMessage message) async {
  try {
    final e2eeService = Get.find<E2eeApiService>();
    final chatController = Get.find<ChatController>();

    // Get sender public key (admin's key for customer messages)
    String? senderPublicKey;
    if (message.senderType == 'ADMIN') {
      senderPublicKey = chatController.adminPublicKey;
    } else {
      // For own messages, use admin's key (the recipient)
      senderPublicKey = chatController.adminPublicKey;
    }

    if (senderPublicKey == null || message.encryptedMessage == null) {
      return '🔐 [No key available]';
    }

    // Decrypt message
    final decrypted = await e2eeService.decryptMessage(
      encryptedMessage: message.encryptedMessage!,
      senderPublicKey: senderPublicKey,
      roomId: message.chatRoomId,
    );

    return decrypted;
  } catch (e) {
    print('❌ Decrypt error: $e');
    return '🔐 [Failed to decrypt]';
  }
}

String _formatTime(DateTime time) {
  return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
}

bool _isMyMessage(ChatMessage message) {
  return message.senderId == Get.find<UserController>().userCurrent.id;
}
