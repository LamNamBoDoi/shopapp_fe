import 'dart:convert';
import 'dart:io';

import 'package:get/get_connect/http/src/response/response.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/api/api_client.dart';
import 'package:shopapp_v1/data/model/user.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class UserRepo {
  final ApiClient apiClient;
  final SharedPreferences sharedPreferences;

  UserRepo({required this.apiClient, required this.sharedPreferences});

  Future<Response> getDetailUser() {
    return apiClient.getData(AppConstants.POST_DETAIL_USER);
  }

  Future<Response> updateUserWithImage(int userId, User user, File? image) {
    final dateFormatter = DateFormat('yyyy-MM-dd');
    final Map<String, String> body = {
      'fullName': user.fullname ?? '',
      'phoneNumber': user.phoneNumber ?? '',
      'address': user.address ?? '',
      'password': user.password ?? '',
      'dateOfBirth': user.dob != null ? dateFormatter.format(user.dob!) : '',
      'facebookAccountId': user.faceAccId?.toString() ?? '0',
      'googleAccountId': user.ggAccId?.toString() ?? '0',
    };

    return apiClient.putMultipartData(
      uri: "${AppConstants.POST_DETAIL_USER}/$userId",
      body: body,
      file: image,
    );
  }

  Future<bool> saveUserCurrent(User user) async {
    return await sharedPreferences.setString(
        AppConstants.USER_CURRENT, jsonEncode(user.toJson()));
  }

  Future<User?> getUserCurrent() async {
    if (sharedPreferences.containsKey(AppConstants.USER_CURRENT)) {
      String? userJson = sharedPreferences.getString(AppConstants.USER_CURRENT);
      if (userJson != null) {
        return User.fromJson(jsonDecode(userJson));
      }
    }
    return null;
  }
}
