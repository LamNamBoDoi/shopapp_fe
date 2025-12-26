import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_v1/controller/address_controller.dart';
import 'package:shopapp_v1/controller/auth_controller.dart';
import 'package:shopapp_v1/controller/category_controller.dart';
import 'package:shopapp_v1/controller/chat_controller.dart';
import 'package:shopapp_v1/controller/localization_controller.dart';
import 'package:shopapp_v1/controller/notification_controller.dart';
import 'package:shopapp_v1/controller/order_controller.dart';
import 'package:shopapp_v1/controller/product_controller.dart';
import 'package:shopapp_v1/controller/review_controller.dart';
import 'package:shopapp_v1/controller/theme_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/controller/websocket_controller.dart';
import 'package:shopapp_v1/controller/wishlist_controller.dart';
import 'package:shopapp_v1/data/api/api_client.dart';
import 'package:shopapp_v1/data/model/language_model.dart';
import 'package:shopapp_v1/data/repository/auth_repo.dart';
import 'package:shopapp_v1/data/repository/category_repo.dart';
import 'package:shopapp_v1/data/repository/chat_repo.dart';
import 'package:shopapp_v1/data/repository/notification_repo.dart';
import 'package:shopapp_v1/data/repository/order_repo.dart';
import 'package:shopapp_v1/data/repository/product_repo.dart';
import 'package:shopapp_v1/data/repository/review_repo.dart';
import 'package:shopapp_v1/data/repository/user_repo.dart';
import 'package:shopapp_v1/data/repository/websocket_repo.dart';
import 'package:shopapp_v1/data/repository/wishlist_repo.dart';
import 'package:shopapp_v1/data/service/chat_cleanup_service.dart';
import 'package:shopapp_v1/data/service/chat_database_service.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
import 'package:shopapp_v1/data/service/e2ee_crypto_service.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

Future<Map<String, Map<String, String>>> init() async {
  // SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();
  Get.lazyPut(() => sharedPreferences, fenix: true);

  final secureStorage = const FlutterSecureStorage();
  Get.lazyPut<FlutterSecureStorage>(() => secureStorage, fenix: true);

  final dbService = ChatDatabaseService();
  await dbService.database;
  Get.lazyPut<ChatDatabaseService>(
    () => ChatDatabaseService(),
    fenix: true,
  );

  Get.lazyPut<ChatCleanupService>(() => ChatCleanupService(), fenix: true);
  Get.lazyPut<E2EECryptoService>(
      () => E2EECryptoService(secureStorage: Get.find()),
      fenix: true);
  Get.lazyPut<E2eeApiService>(() => E2eeApiService(apiClient: Get.find()),
      fenix: true);
  // API Client
  Get.lazyPut(
      () => ApiClient(
          appBaseUrl: AppConstants.BASE_URL, sharedPreferences: Get.find()),
      fenix: true);

  // Repositories
  Get.lazyPut(
      () => AuthRepo(apiClient: Get.find(), sharedPreferences: Get.find()),
      fenix: true);
  Get.lazyPut(() => CategoryRepo(apiClient: Get.find()), fenix: true);
  Get.lazyPut(
      () => ProductRepo(
          sharedPreferences: sharedPreferences, apiClient: Get.find()),
      fenix: true);
  Get.lazyPut(() => OrderRepo(apiClient: Get.find()), fenix: true);
  Get.lazyPut(
      () =>
          UserRepo(sharedPreferences: sharedPreferences, apiClient: Get.find()),
      fenix: true);
  Get.lazyPut(() => WishlistRepo(apiClient: Get.find()), fenix: true);
  Get.lazyPut(() => ReviewRepo(apiClient: Get.find()), fenix: true);
  Get.lazyPut(() => WebsocketRepo(sharedPreferences: Get.find()), fenix: true);
  Get.lazyPut(
      () => ChatRepo(apiClient: Get.find(), sharedPreferences: Get.find()),
      fenix: true);
  Get.lazyPut(
      () => NotificationRepo(
          apiClient: Get.find(), sharedPreferences: Get.find()),
      fenix: true);

  // Controllers
  Get.lazyPut(() => LocalizationController(sharedPreferences: Get.find()),
      fenix: true);
  Get.lazyPut(() => ThemeController(sharedPreferences: Get.find()),
      fenix: true);
  Get.lazyPut(() => AuthController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => CategoryController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => ProductController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => OrderController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => UserController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => WishlistController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => ReviewController(repo: Get.find()), fenix: true);
  Get.put(PersistentTabController(initialIndex: 0), permanent: true);
  Get.lazyPut(() => ChatController(repo: Get.find()), fenix: true);
  Get.lazyPut(() => WebsocketController(repo: Get.find()), fenix: true);
  Get.lazyPut(
      () => NotificationController(
          repo: Get.find(), sharedPreferences: Get.find()),
      fenix: true);
  Get.lazyPut(() => AddressController());
  // Load languages
  Map<String, Map<String, String>> languages = {};
  for (LanguageModel languageModel in AppConstants.languages) {
    String jsonStringValues = await rootBundle
        .loadString('assets/language/${languageModel.languageCode}.json');
    Map<String, dynamic> mappedJson = json.decode(jsonStringValues);
    Map<String, String> _json = {};
    mappedJson.forEach((key, value) {
      _json[key] = value.toString();
    });
    languages['${languageModel.languageCode}_${languageModel.countryCode}'] =
        _json;
  }

  return languages;
}
