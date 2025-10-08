import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:shopapp_v1/controller/localization_controller.dart';
import 'package:shopapp_v1/controller/theme_controller.dart';
import 'package:shopapp_v1/firebase_options.dart';
import 'package:shopapp_v1/helper/notification_helper.dart';
import 'package:shopapp_v1/helper/route_helper.dart';
import 'package:shopapp_v1/theme/dark_theme.dart';
import 'package:shopapp_v1/theme/light_theme.dart';
import 'package:shopapp_v1/utils/app_constants.dart';
import 'package:shopapp_v1/utils/messages.dart';
import 'helper/get_di.dart' as di;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  try {
    if (GetPlatform.isMobile) {
      await NotificationHelper.requestNotificationPermission();
      final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
          FlutterLocalNotificationsPlugin();
      await NotificationHelper.initialize(flutterLocalNotificationsPlugin);
      FirebaseMessaging.onBackgroundMessage(myBackgroundMessageHandler);

      String? token = await FirebaseMessaging.instance.getToken();
      print("FCM Token: $token");
    }
  } catch (e) {
    print('Lỗi khi khởi tạo thông báo: $e');
  }

  Map<String, Map<String, String>> languages = await di.init();
  runApp(MyApp(
    languages: languages,
  ));
}

class MyApp extends StatelessWidget {
  final Map<String, Map<String, String>>? languages;

  const MyApp({super.key, this.languages});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(builder: (themeController) {
      return GetBuilder<LocalizationController>(builder: (localizeController) {
        return GetMaterialApp(
          title: AppConstants.APP_NAME,
          debugShowCheckedModeBanner: false,
          theme: themeController.darkTheme!
              ? themeController.darkColor == null
                  ? dark()
                  : dark(color: themeController.darkColor!)
              : themeController.lightColor == null
                  ? light()
                  : light(color: themeController.lightColor!),
          initialRoute: RouteHelper.splash,
          getPages: RouteHelper.routes,
          locale: localizeController.locale,
          translations: Messages(languages: languages),
          fallbackLocale: Locale(AppConstants.languages[0].languageCode,
              AppConstants.languages[0].countryCode),
        );
      });
    });
  }
}
