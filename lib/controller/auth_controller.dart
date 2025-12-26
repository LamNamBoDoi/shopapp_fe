import 'package:get/get.dart';
import 'package:logger/logger.dart';
import 'package:shopapp_v1/data/model/user.dart';
import 'package:shopapp_v1/data/repository/auth_repo.dart';
import 'package:shopapp_v1/data/response/TokenResponse.dart';
import 'package:shopapp_v1/data/service/e2ee_crypto_service.dart';
import 'package:shopapp_v1/data/service/chat_cleanup_service.dart';

class AuthController extends GetxController implements GetxService {
  final AuthRepo repo;
  AuthController({required this.repo});
  final E2EECryptoService e2eeService = Get.find<E2EECryptoService>();

  bool _loading = false;
  bool _isLoggedIn = false;

  bool get isLoggedIn => _isLoggedIn;
  bool get loading => _loading;
  Future<int> login(String username, String password) async {
    _loading = true;
    update();

    try {
      Response response =
          await repo.login(username: username, password: password);

      if (response.statusCode == 200) {
        final tokenResponse = TokenResponse.fromJson(response.body['payload']);
        await repo.saveUserToken(tokenResponse.token ?? "");
        _isLoggedIn = true;

        // 🔐 Initialize E2EE keys (registration will be done in SignInScreen)
        await e2eeService.initializeKeys();
      } else {
        // Bạn có thể xử lý lỗi cụ thể hơn ở đây nếu muốn
        print("Login failed: ${response.statusText}");
      }

      return response.statusCode!;
    } catch (e) {
      print("Exception during login: $e");
      return -1;
    } finally {
      _loading = false;
      update();
    }
  }

  Future<int> signUp(User user) async {
    _loading = true;
    update();

    try {
      Response response = await repo.signup(user);

      return response.statusCode!;
    } catch (e) {
      print("Exception during sign up: $e");
      return -1;
    } finally {
      _loading = false;
      update();
    }
  }

  void checkLogin() {
    _isLoggedIn = repo.isLoggedIn();
    Logger().i("User is logged in: $_isLoggedIn");
    update();
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    // 🔐 Keep E2EE keys for message history (like WhatsApp)
    // Only clear keys when user explicitly disables E2EE

    // 💬 Clear chat cache on logout
    try {
      final chatCleanup = Get.find<ChatCleanupService>();
      await chatCleanup.handleLogout();
    } catch (e) {
      print('Chat cleanup error: $e');
    }
  }
}
