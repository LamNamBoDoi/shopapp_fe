import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shopapp_v1/controller/auth_controller.dart';
import 'package:shopapp_v1/controller/category_controller.dart';
import 'package:shopapp_v1/controller/product_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/helper/route_helper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final userCtl = Get.find<UserController>();
  final productCtl = Get.find<ProductController>();
  final categoryCtl = Get.find<CategoryController>();
  final authCtl = Get.find<AuthController>();
  double progressValue = 0.0;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    await productCtl.getListProductPage();
    setState(() {
      progressValue = 0.5;
    });

    await categoryCtl.getListCategoryPage();
    setState(() {
      progressValue = 1.0;
    });

    authCtl.checkLogin();

    await Future.delayed(const Duration(milliseconds: 200));
    Get.offNamed(RouteHelper.dashboard);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF10B981),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(),
            Image.asset(
              'assets/icon/icon_shop.png',
              width: 150,
              height: 150,
            ),
            const SizedBox(),
            Column(
              children: [
                SizedBox(
                  width: 200,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progressValue,
                      color: Colors.white,
                      backgroundColor: Colors.white24,
                      minHeight: 6,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'please_wait'.tr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
