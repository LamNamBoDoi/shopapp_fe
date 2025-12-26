import 'dart:io';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/model/user.dart';
import 'package:shopapp_v1/data/repository/user_repo.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';

class UserController extends GetxController implements GetxService {
  final UserRepo repo;
  UserController({required this.repo});

  User _userCurrent = User();
  User get userCurrent => _userCurrent;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> getCurrentUser() async {
    Response response = await repo.getDetailUser();
    if (response.statusCode == 200) {
      var responseData = response.body["payload"];
      if (responseData is Map<String, dynamic>) {
        _userCurrent = User.fromJson(responseData);
        saveUserToPrefs();
      }
    }
  }

  Future<void> saveUserToPrefs() async {
    await repo.saveUserCurrent(_userCurrent);
  }

  Future<void> loadUserFromPrefs() async {
    await repo.getUserCurrent().then((user) {
      if (user != null) {
        _userCurrent = user;
      }
    });
  }

  Future<int> updateUserInfo(User user, File? image) async {
    _isLoading = true;
    update();

    int result = 0;

    try {
      Response response = await repo.updateUserWithImage(user.id!, user, image);
      if (response.statusCode == 200) {
        var responseData = response.body["payload"];
        if (responseData is Map<String, dynamic>) {
          _userCurrent = User.fromJson(responseData);
        }
        result = 200;
      }
    } catch (e) {
      print("Update error: $e");
    } finally {
      _isLoading = false;
      update();
    }

    return result;
  }

  Future<void> clearUser() async {
    _userCurrent = User();
    update();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  /// Change password với E2EE key re-encryption
  /// Uses 2-step process: prepare → complete
  Future<int> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    update();

    try {
      // Get E2EE service
      final e2eeApiService = Get.find<E2eeApiService>();

      // Change password (backend will provide conversation IDs in prepare step)
      final success = await e2eeApiService.changePassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
      );

      if (success) {
        print('✅ Password changed successfully with E2EE re-encryption');
        return 200;
      } else {
        print('❌ Failed to change password');
        return 400;
      }
    } catch (e) {
      print('❌ Error changing password: $e');
      return 500;
    } finally {
      _isLoading = false;
      update();
    }
  }
}
