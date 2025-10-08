import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/api/api_client.dart';
import 'package:shopapp_v1/data/model/body/chat_room.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class ChatRepo {
  final ApiClient apiClient;
  final SharedPreferences sharedPreferences;
  ChatRepo({required this.apiClient, required this.sharedPreferences});

  Future<Response> getChatHistory(int roomId) async {
    return apiClient.getData(
        "${AppConstants.CHAT}${AppConstants.GET_CHAT_HISTORY}/$roomId");
  }

  Future<Response> getChatHistoryPaginated(
      int roomId, int page, int size) async {
    return apiClient.getData(
        "${AppConstants.CHAT}${AppConstants.GET_CHAT_HISTORY}/$roomId/paginated",
        query: {'page': page.toString(), 'size': size.toString()});
  }

  Future<Response> createOrGetRoom(ChatRoom chatRoom) async {
    return apiClient.postData(
        "${AppConstants.CHAT}/room", jsonEncode(chatRoom.toJson()), {});
  }

  Future<void> markAsRead(int messageId) async {
    await apiClient.putData("${AppConstants.CHAT}$messageId/read", {});
  }
}
