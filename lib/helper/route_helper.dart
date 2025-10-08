import 'package:get/get.dart';
import 'package:shopapp_v1/screen/dashboard/dashboard_screen.dart';
import 'package:shopapp_v1/screen/home/home_screen.dart';
import 'package:shopapp_v1/screen/sign_in/sign_in_screen.dart';
import 'package:shopapp_v1/screen/splash/splash_screen.dart';

class RouteHelper {
  static const String initial = '/';
  static const String signIn = '/sign-in';
  static const String signUp = '/sign-up';
  static const String home = '/home';
  static const String dashboard = '/dashboard';
  static const String splash = '/splash';

  static String getInitialRoute() => initial;
  static String getSignInRoute() => signIn;
  static String getSignUpRoute() => signUp;
  static String getSplashRoute() => splash;
  static String getDashboardRoute() => dashboard;

  static List<GetPage> routes = [
    GetPage(name: signIn, page: () => SignInScreen()),
    GetPage(name: splash, page: () => SplashScreen()),
    GetPage(name: home, page: () => HomeScreen()),
    GetPage(name: dashboard, page: () => DashboardScreen()),
  ];
}
