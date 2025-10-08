import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shopapp_v1/controller/chat_controller.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/model/body/chat_room.dart';
import 'package:shopapp_v1/data/repository/websocket_repo.dart';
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

  int? chatRoomId;
  late final ChatController chatController;
  late final WebsocketRepo websocketRepo;

  @override
  void initState() {
    super.initState();
    chatController = Get.find<ChatController>();
    websocketRepo = Get.find<WebsocketRepo>();

    _initChatRoomAndConnect();
  }

  Future<void> _initChatRoomAndConnect() async {
    try {
      // Lấy hoặc tạo room từ ChatController (API)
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
        // Cài đặt callback để thực hiện các hành động sau khi WebSocket kết nối thành công
        websocketRepo.onConnected = () {
          // Đăng ký nhận tin nhắn phòng chat sau khi kết nối thành công
          websocketRepo.subscribeToRoom(chatRoomId!);
          websocketRepo.joinRoom(chatRoomId!, currentUserId);
          print('WebSocket connected and subscribed to room $chatRoomId');
        };

        // Cài đặt callback nhận tin nhắn
        websocketRepo.onMessageReceived = (ChatMessage message) {
          print('Tin nhắn nhận được: ${message.message}');
          chatController.addMessage(message);
          _scrollToBottom();
        };

        // Kết nối websocket
        websocketRepo.init();
        websocketRepo.connect();

        // Load lịch sử chat từ ChatController
        await chatController.getChatHistory(chatRoomId!);
      }
    } catch (e) {
      print('Lỗi lấy room chat: $e');
    }
  }

  @override
  void dispose() {
    if (chatRoomId != null) {
      websocketRepo.leaveRoom(chatRoomId!, currentUserId);
    }
    websocketRepo.disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty || chatRoomId == null) return;

    final newMessage = ChatMessage(
      chatRoomId: chatRoomId!,
      senderId: currentUserId,
      receiverId: adminId,
      senderType: "CUSTOMER",
      message: text,
      messageType: "TEXT",
      isRead: false,
    );

    websocketRepo.sendMessage(chatRoomId!, newMessage);

    chatController.getChatHistory(chatRoomId!);

    _messageController.clear();
    _scrollToBottom();
    FocusScope.of(context).unfocus();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo),
              title: const Text('Chọn ảnh'),
              onTap: () {
                Navigator.pop(context);
                _selectImage();
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam),
              title: const Text('Chọn video'),
              onTap: () {
                Navigator.pop(context);
                _selectVideo();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _selectImage() {
    // TODO: Implement image selection logic
  }

  void _selectVideo() {
    // TODO: Implement video selection logic
  }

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
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  _scrollController
                      .jumpTo(_scrollController.position.maxScrollExtent);
                }
              });

              return Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withOpacity(0.3),
                ),
                child: chatRoomId == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: chatCtl.messages.length,
                        itemBuilder: (context, index) {
                          final message = chatCtl.messages[index];
                          return MessageBubbleWidget(
                              message: message, theme: theme);
                        },
                      ),
              );
            }),
          ),
          _buildMessageInput(theme),
        ],
      ),
    );
  }

  Widget _buildMessageInput(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Colors.grey.withOpacity(0.2),
            width: 0.5,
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
          // Attach button
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: IconButton(
              onPressed: _showAttachmentOptions,
              icon: Icon(
                Icons.attach_file,
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Text input
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.3),
                  width: 1,
                ),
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
                    vertical: 12,
                  ),
                ),
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Send button
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: IconButton(
              onPressed: _sendMessage,
              icon: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
