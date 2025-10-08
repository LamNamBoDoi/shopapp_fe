import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class MessageBubbleWidget extends StatelessWidget {
  MessageBubbleWidget({required this.message, required this.theme, super.key});
  final ChatMessage message;
  final ThemeData theme;
  final userCtl = Get.find<UserController>();
  @override
  Widget build(BuildContext context) {
    final isMe = _isMyMessage(message);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Center(
        child: Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) ...[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      theme.colorScheme.primary.withOpacity(0.7),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  message.senderType == "ADMIN"
                      ? Icons.support_agent
                      : Icons.person,
                  color: Colors.white,
                  size: 18,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isMe
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: isMe
                        ? const Radius.circular(16)
                        : const Radius.circular(4),
                    bottomRight: isMe
                        ? const Radius.circular(4)
                        : const Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Message content based on type
                    _buildMessageContent(message, theme, isMe),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _formatTime(message.createdAt ?? DateTime.now()),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isMe
                                ? Colors.white.withOpacity(0.7)
                                : theme.colorScheme.onSurface.withOpacity(0.6),
                            fontSize: 11,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            (message.isRead ?? false)
                                ? Icons.done_all
                                : Icons.done,
                            size: 14,
                            color: (message.isRead ?? false)
                                ? Colors.blue[300]
                                : Colors.white.withOpacity(0.7),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (isMe) ...[
              const SizedBox(width: 8),
              // User avatar
              ClipRRect(
                borderRadius: BorderRadius.circular(55),
                child: userCtl.userCurrent.thumbnail != null &&
                        userCtl.userCurrent.thumbnail != ""
                    ? Image.network(
                        "${AppConstants.BASE_URL}${AppConstants.GET_PRODUCT}/images/${userCtl.userCurrent.thumbnail!}",
                        width: 30,
                        height: 30,
                        fit: BoxFit.cover,
                      )
                    : Image.asset(
                        'assets/images/default_avatar.png',
                        width: 70,
                        height: 70,
                        fit: BoxFit.cover,
                      ),
              )
            ],
          ],
        ),
      ),
    );
  }
}

Widget _buildMessageContent(ChatMessage message, ThemeData theme, bool isMe) {
  switch (message.messageType) {
    case "IMAGE":
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey[200],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                message.message ?? '', // URL của ảnh
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(Icons.broken_image, size: 50),
                  );
                },
              ),
            ),
          ),
        ],
      );

    case "VIDEO":
      return Container(
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey[200],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.black26,
                child: const Icon(
                  Icons.videocam,
                  size: 50,
                  color: Colors.white,
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: () {
                  // Handle video play
                  _playVideo(message.message ?? '');
                },
                icon: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ],
        ),
      );

    case "TEXT":
    default:
      return Text(
        message.message ?? '',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: isMe ? Colors.white : theme.colorScheme.onSurface,
          height: 1.4,
        ),
      );
  }
}

void _playVideo(String videoUrl) {
  // Implement video playing logic
  // Có thể sử dụng video_player package
}
String _formatTime(DateTime time) {
  return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
}

bool _isMyMessage(ChatMessage message) {
  return message.senderId == Get.find<UserController>().userCurrent.id;
}
