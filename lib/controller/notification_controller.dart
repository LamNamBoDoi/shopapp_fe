import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/data/model/body/notification_model.dart';
import 'package:shopapp_v1/data/model/pageable_response.dart';
import 'package:shopapp_v1/data/repository/notification_repo.dart';

class NotificationController extends GetxController implements GetxService {
  final NotificationRepo repo;
  final SharedPreferences sharedPreferences;
  final List<NotificationModel> _notificationList = [];
  List<NotificationModel> get notificationList => _notificationList;

  var unreadCount = 0.obs;

  NotificationController({required this.repo, required this.sharedPreferences});

  Future<void> getNotificationList(int userId,
      {int page = 0, int size = 20, bool append = false}) async {
    Response response = await repo.getUserNotifications(userId, page, size);
    if (response.statusCode == 200) {
      PageableResponse<NotificationModel> pagedResponse =
          PageableResponse<NotificationModel>.fromJson(
              response.body["payload"], NotificationModel.fromJson);

      if (!append) {
        _notificationList.clear();
      }
      _notificationList.addAll(pagedResponse.content);
      update();
    } else {
      print("Failed to load notifications: ${response.statusText}");
    }
  }

  Future<void> fetchUnreadCount(int userId) async {
    Response response = await repo.getUnreadCount(userId: userId);
    if (response.statusCode == 200) {
      unreadCount.value = response.body;
    } else {
      print("Failed to fetch unread count: ${response.statusText}");
    }
  }

  Future<void> markAsRead(int notificationId, int userId) async {
    Response response = await repo.markAsRead(notificationId, userId);
    if (response.statusCode == 200) {
      int index = _notificationList.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _notificationList[index] =
            _notificationList[index].copyWith(isRead: true);
      }
      if (unreadCount.value > 0) {
        unreadCount.value = unreadCount.value - 1;
      }
      update();
    } else {
      print("Failed to mark notification as read: ${response.statusText}");
    }
  }

  Future<void> registerDevice(
      int userId, String deviceToken, String deviceType) async {
    Response response = await repo.registerDevice(
        userId: userId, deviceToken: deviceToken, deviceType: deviceType);
    if (response.statusCode == 200) {
      // Lưu trạng thái đã đăng ký vào SharedPreferences
      await sharedPreferences.setBool('device_registered', true);
      print("Device registered successfully");
      // Hiển thị thông báo cho user nếu cần
      // Get.snackbar('Thông báo', 'Thiết bị đã đăng ký nhận thông báo');
    } else {
      print("Failed to register device: ${response.statusText}");
      // Có thể thử lại hoặc báo lỗi cho user
      // Get.snackbar('Lỗi', 'Đăng ký thiết bị thất bại, thử lại sau');
    }
  }
}
