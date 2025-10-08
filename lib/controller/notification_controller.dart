import 'package:get/get.dart';
import 'package:shopapp_v1/data/model/body/notification_model.dart';
import 'package:shopapp_v1/data/model/pageable_response.dart';
import 'package:shopapp_v1/data/repository/notification_repo.dart';

class NotificationController extends GetxController implements GetxService {
  final NotificationRepo repo;
  final List<NotificationModel> _notificationList = [];
  List<NotificationModel> get notificationList => _notificationList;

  var unreadCount = 0.obs;

  NotificationController({required this.repo});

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
}
