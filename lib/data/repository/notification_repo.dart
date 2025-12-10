import 'dart:convert';

import 'package:get/get_connect/http/src/response/response.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/api/api_client.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class NotificationRepo {
  final ApiClient apiClient;
  final SharedPreferences sharedPreferences;

  NotificationRepo({required this.apiClient, required this.sharedPreferences});

  Future<Response> registerDevice({
    required int userId,
    required String deviceToken,
    String? deviceName,
    required String deviceType,
  }) async {
    Map<String, String> _header = {
      'Content-Type': 'application/json',
    };

    final queryParams = [
      'userId=$userId',
      'deviceToken=$deviceToken',
      'deviceType=$deviceType',
      if (deviceName != null) 'deviceName=$deviceName',
    ].join('&');

    final url = '${AppConstants.REGISTER_DEVICE}?$queryParams';

    return await apiClient.postData(url, null, _header);
  }

  Future<Response> getUserNotifications(int userId, int page, int size) async {
    return await apiClient.getData(
        AppConstants.GET_NOTIFICATION_USER + "/" + userId.toString(),
        query: {'page': page.toString(), 'size': size.toString()});
  }

  Future<Response> getUnreadCount({required int userId}) async {
    return await apiClient.getData(
      "${AppConstants.GET_NOTIFICATION_USER}/$userId/unread-count",
    );
  }

  Future<Response> markAsRead(int notificationId, int userId) async {
    final uri = "/notifications/$notificationId/read?userId=$userId";
    return await apiClient.putData(uri, null);
  }
}
