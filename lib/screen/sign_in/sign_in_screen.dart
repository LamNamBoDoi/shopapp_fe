import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:shopapp_v1/controller/auth_controller.dart';
import 'package:shopapp_v1/controller/notification_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/data/service/e2ee_api_service.dart';
import 'package:shopapp_v1/screen/dashboard/dashboard_screen.dart';
import 'package:shopapp_v1/screen/sign_up/sign_up_screen.dart';
import 'package:shopapp_v1/utils/color_resource.dart';
import 'package:shopapp_v1/view/custom_button.dart';
import 'package:shopapp_v1/view/custom_logo.dart';
import 'package:shopapp_v1/view/custom_snackbar.dart';
import 'package:shopapp_v1/view/custom_textfield.dart';

class SignInScreen extends StatefulWidget {
  SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  TextEditingController phoneNumberCtrl = TextEditingController();
  TextEditingController passwordCtrl = TextEditingController();
  Rx<bool> obsureText = true.obs;
  final userCtrl = Get.find<UserController>();
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
          body: Stack(
        children: [
          GetBuilder<AuthController>(builder: (ctl) {
            return Opacity(
              opacity: ctl.loading ? 0.3 : 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  customLogo(),
                  SizedBox(
                    height: 30,
                  ),
                  Text(
                    "Welcome Back!",
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(
                    height: 10,
                  ),
                  Text(
                    "Let's login to continue",
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Colors.black45),
                  ),
                  SizedBox(
                    height: 20,
                  ),
                  CustomTextField(
                    labelText: "Phone number",
                    hintText: "+84 123 456 789",
                    controller: phoneNumberCtrl,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone,
                  ),
                  Obx(
                    () => Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      child: TextField(
                        controller: passwordCtrl,
                        obscureText: obsureText.value,
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.symmetric(
                              vertical: 13, horizontal: 20),
                          prefixIcon: Icon(Icons.lock),
                          labelText: "Password",
                          hintText: "●●●●●●",
                          suffixIcon: GestureDetector(
                            onTap: () => obsureText.value = !obsureText.value,
                            child: Icon(
                              obsureText.value
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 20,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 30,
                  ),
                  CustomButton(
                      labelButton: "Login",
                      onTap: () async {
                        // Navigator.push(
                        //   context,
                        //   MaterialPageRoute(
                        //       builder: (context) => DashboardScreen()),
                        // );
                        await ctl
                            .login(phoneNumberCtrl.text, passwordCtrl.text)
                            .then((value) async {
                          if (value == 200) {
                            await userCtrl.getCurrentUser();

                            // 🔐 Register E2EE public key
                            try {
                              final e2eeApiService = Get.find<E2eeApiService>();
                              final registered =
                                  await e2eeApiService.registerPublicKey();
                              if (registered) {
                                print(
                                    '✅ E2EE public key registered successfully');
                              } else {
                                print('⚠️ Failed to register E2EE public key');
                              }
                            } catch (e) {
                              print('❌ E2EE registration error: $e');
                            }

                            String? token =
                                await FirebaseMessaging.instance.getToken();
                            Get.find<PersistentTabController>().jumpToTab(0);
                            Get.find<NotificationController>().registerDevice(
                                userCtrl.userCurrent.id ?? -1,
                                token ?? '',
                                "MOBILE");
                            Get.offAll(DashboardScreen());
                          } else {
                            showCustomFlash(
                                "Tài khoản hoặc mật khẩu không đúng".tr,
                                Get.context!,
                                isError: true);
                          }
                        });
                      }),
                  SizedBox(
                    height: 10,
                  ),
                  Text.rich(
                      textAlign: TextAlign.center,
                      TextSpan(children: [
                        TextSpan(
                          text: "Don't have an account? ",
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.grey,
                          ),
                        ),
                        TextSpan(
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => SignUpScreen()),
                              );
                            },
                          text: "Sign up",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: ColorResources.getTextColor1(),
                          ),
                        ),
                      ]))
                ],
              ),
            );
          }),
          Positioned(
            top: 40,
            left: 10,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 6,
                  ),
                ],
              ),
              child: IconButton(
                onPressed: () {
                  Get.back();
                },
                icon: Icon(Icons.arrow_back),
              ),
            ),
          )
        ],
      )),
    );
  }
}
