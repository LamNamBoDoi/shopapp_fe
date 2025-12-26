import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:shopapp_v1/controller/auth_controller.dart';
import 'package:shopapp_v1/controller/order_controller.dart';
import 'package:shopapp_v1/controller/product_controller.dart';
import 'package:shopapp_v1/controller/user_controller.dart';
import 'package:shopapp_v1/controller/wishlist_controller.dart';
import 'package:shopapp_v1/helper/route_helper.dart';
import 'package:shopapp_v1/screen/cart/cart_screen.dart';
import 'package:shopapp_v1/screen/home/home_screen.dart';
import 'package:shopapp_v1/screen/like/like_screen.dart';
import 'package:shopapp_v1/screen/profile/profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  PersistentTabController get _controller =>
      Get.find<PersistentTabController>();

  @override
  void initState() {
    super.initState();
    Get.find<UserController>().loadUserFromPrefs();
  }

  Future<void> _handleTabChange(int index) async {
    final user = Get.find<UserController>().userCurrent;
    final authCtl = Get.find<AuthController>();

    if (index == 1 || index == 2 || index == 3) {
      if (authCtl.isLoggedIn == false) {
        Future.microtask(() {
          _controller.jumpToTab(0);
        });
        Get.toNamed(RouteHelper.signIn);
        return;
      } else {
        if (user.id == null) {
          await Get.find<UserController>().loadUserFromPrefs();
        }
        _loadTabData(index, user);
      }
    }
  }

  void _loadTabData(int index, user) {
    switch (index) {
      case 0:
        Get.find<ProductController>().getListProductPage();
        break;
      case 1:
        Get.find<ProductController>().getProductIds().then((_) {
          Get.find<ProductController>().isSelectAll.value = true;
          Get.find<ProductController>().updateTotalMoney();
        }).catchError((e) {
          print('Cart load error: $e');
        });
        break;
      case 2:
        if (user.id != null) {
          Get.find<WishlistController>()
              .getWishlistByUserId(user)
              .catchError((e) {
            print('Wishlist load error: $e');
          });
        }
        break;
      case 3:
        if (user.id != null) {
          Get.find<OrderController>()
              .getListOrderByUserId(user.id!)
              .catchError((e) {
            print('Order load error: $e');
          });
        }
        break;
    }
  }

  List<Widget> _buildScreens() {
    return const [
      HomeScreen(),
      CartScreen(),
      LikeScreen(),
      ProfileScreen(),
    ];
  }

  List<PersistentBottomNavBarItem> _navBarsItems(ThemeData theme) {
    return [
      PersistentBottomNavBarItem(
        icon: Icon(
          Icons.home_outlined,
          color: theme.colorScheme.secondary,
        ),
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.secondary,
        ),
        title: "Home",
      ),
      PersistentBottomNavBarItem(
        icon: Icon(
          Icons.shopping_cart_outlined,
          color: theme.colorScheme.secondary,
        ),
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.secondary,
        ),
        title: "Cart",
      ),
      PersistentBottomNavBarItem(
        icon: Icon(
          Icons.favorite_outline,
          color: theme.colorScheme.secondary,
        ),
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.secondary,
        ),
        title: "Wishlist",
      ),
      PersistentBottomNavBarItem(
        icon: Icon(
          Icons.person_outline,
          color: theme.colorScheme.secondary,
        ),
        title: "Profile",
        textStyle: theme.textTheme.bodyLarge?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.secondary,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Scaffold(
        body: PersistentTabView(
          context,
          controller: _controller,
          screens: _buildScreens(),
          items: _navBarsItems(theme),
          confineToSafeArea: true,
          onItemSelected: _handleTabChange,
          backgroundColor: theme.colorScheme.surface,
          navBarStyle: NavBarStyle.style1,
          decoration: NavBarDecoration(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            colorBehindNavBar: theme.scaffoldBackgroundColor,
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                spreadRadius: 3,
                offset: Offset(0, -1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
