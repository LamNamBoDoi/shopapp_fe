import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/model/body/chat_message.dart';
import 'package:shopapp_v1/utils/app_constants.dart';
import 'package:stomp_dart_client/stomp.dart';
import 'package:stomp_dart_client/stomp_config.dart';
import 'package:stomp_dart_client/stomp_frame.dart';

class WebsocketRepo {
  StompClient? _stompClient;
  bool _isConnected = false;

  final SharedPreferences sharedPreferences;
  String? token;
  WebsocketRepo({required this.sharedPreferences}) {
    token = sharedPreferences.getString(AppConstants.TOKEN) ?? "";
    init();
  }
  Function(ChatMessage)? onMessageReceived;
  Function(Map<String, dynamic>)? onTypingReceived;
  Function(Map<String, dynamic>)? onNotificationReceived;
  Function()? onConnected;

  void init() {
    _stompClient = StompClient(
      config: StompConfig(
        url: '${AppConstants.BASE_WEBSOCKET_URL}?token=$token',
        onConnect: _onConnect,
        onDisconnect: _onDisconnect,
        onStompError: _onError,
        onWebSocketError: _onWebSocketError,
        stompConnectHeaders: token != null ? {'Authorization': '$token'} : {},
        webSocketConnectHeaders:
            token != null ? {'Authorization': '$token'} : {},
      ),
    );
  }

  void connect() {
    if (_stompClient != null && !_isConnected) {
      print("Connecting to WebSocket at: ${AppConstants.BASE_WEBSOCKET_URL}");
      print("Token đang dùng: $token");
      _stompClient!.activate();
    }
  }

  void disconnect() {
    if (_stompClient != null && _isConnected) {
      _stompClient!.deactivate();
    }
  }

  void _onConnect(StompFrame frame) {
    _isConnected = true;
    print('WebSocket connected');
    onConnected?.call();
  }

  void _onDisconnect(StompFrame frame) {
    _isConnected = false;
    print('WebSocket disconnected');
  }

  void _onError(StompFrame frame) {
    print('STOMP Error: ${frame.body}');
  }

  void _onWebSocketError(dynamic error) {
    print('WebSocket Error: $error');
  }

  void subscribeToRoom(int roomId) {
    print("Subscribing to room $roomId");
    if (_stompClient != null && _isConnected) {
      _stompClient?.subscribe(
        destination: '/topic/room/$roomId',
        callback: (StompFrame frame) {
          print("Received raw: ${frame.body}");
          if (frame.body != null) {
            final messageData = json.decode(frame.body!);
            final message = ChatMessage.fromJson(messageData);
            print('Đã nhận message: ${message.message}');
            onMessageReceived?.call(message);
          }
        },
      );
    } else {
      print("Không thể subscribe, chưa kết nối websocket.");
    }
  }

  void subscribeToTyping(int roomId) {
    if (_stompClient != null && _isConnected) {
      _stompClient?.subscribe(
        destination: '/topic/typing/$roomId',
        callback: (StompFrame frame) {
          if (frame.body != null) {
            final typingData = json.decode(frame.body!);
            onTypingReceived?.call(typingData);
          }
        },
      );
    }
  }

  void subscribeToNotifications(int userId) {
    if (_stompClient != null && _isConnected) {
      _stompClient?.subscribe(
        destination: '/topic/notifications/$userId',
        callback: (StompFrame frame) {
          if (frame.body != null) {
            final notificationData = json.decode(frame.body!);
            onNotificationReceived?.call(notificationData);
          }
        },
      );
    }
  }

  void sendMessage(int roomId, ChatMessage message) {
    if (_stompClient == null) {
      print("STOMP client null");
      return;
    }
    if (!_isConnected) {
      print("STOMP chưa connect");
      return;
    }

    _stompClient!.send(
      destination: '/app/chat.send/$roomId',
      body: json.encode(message.toJson()),
    );
  }

  void sendTyping(int roomId, int userId, bool isTyping) {
    if (_stompClient != null && _isConnected) {
      _stompClient?.send(
        destination: '/app/chat.typing/$roomId',
        body: json.encode({
          'userId': userId,
          'isTyping': isTyping,
        }),
      );
    }
  }

  void joinRoom(int roomId, int userId) {
    if (_stompClient != null && _isConnected) {
      _stompClient?.send(
        destination: '/app/chat.join/$roomId',
        body: json.encode({'userId': userId}),
      );
    }
  }

  void leaveRoom(int roomId, int userId) {
    if (_stompClient != null && _isConnected) {
      _stompClient?.send(
        destination: '/app/chat.leave/$roomId',
        body: json.encode({'userId': userId}),
      );
    }
  }
}
