import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shopapp_v1/data/model/body/address.dart';
import 'package:shopapp_v1/utils/app_constants.dart';

class AddressController extends GetxController implements GetxService {
  final RxList<Province> provinces = <Province>[].obs;
  final RxList<Ward> wards = <Ward>[].obs;
  final Rx<Province?> selectedProvince = Rx<Province?>(null);
  final Rx<Ward?> selectedWard = Rx<Ward?>(null);
  final RxBool isLoadingProvinces = true.obs;
  final RxBool isLoadingWards = false.obs;
  final RxBool isLoadingMap = false.obs;
  final Rx<LatLng?> currentLocation = Rx<LatLng?>(null);
  Timer? _debounce;

  void initialize(AddressData? initialAddress) async {
    await getProvinces();
    if (initialAddress != null && initialAddress.provinceName != null) {
      selectedProvince.value = provinces.firstWhereOrNull(
          (p) => p.name.contains(initialAddress.provinceName!));
      if (selectedProvince.value != null) {
        await getWards(selectedProvince.value!.code);
        if (initialAddress.wardName != null) {
          selectedWard.value = wards.firstWhereOrNull(
              (w) => w.name.contains(initialAddress.wardName!));
        }
        if (canConfirm(initialAddress.houseNumber ?? '')) {
          await updateMapLocation(initialAddress.houseNumber ?? '');
        }
      }
    }
  }

  Future<void> getProvinces() async {
    isLoadingProvinces.value = true;
    try {
      final response =
          await http.get(Uri.parse('${AppConstants.BASE_ADDRESS}'));
      if (response.statusCode == 200) {
        final jsonData = json.decode(utf8.decode(response.bodyBytes));
        List data;
        if (jsonData is Map && jsonData.containsKey('provinces')) {
          data = jsonData['provinces'] as List;
        } else if (jsonData is List) {
          data = jsonData;
        } else {
          throw Exception('Invalid provinces data format');
        }
        provinces.value = data.map((e) => Province.fromJson(e)).toList();
      } else {
        throw Exception('Failed to load provinces: ${response.statusCode}');
      }
    } catch (e) {
      Get.snackbar(
        'Lỗi',
        'Không thể tải danh sách tỉnh/thành phố: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.shade100,
      );
    }
    isLoadingProvinces.value = false;
  }

  Future<void> getWards(String provinceCode) async {
    isLoadingWards.value = true;
    selectedWard.value = null;
    wards.clear();
    try {
      final response = await http.get(
          Uri.parse('${AppConstants.BASE_ADDRESS}/$provinceCode/communes'));
      if (response.statusCode == 200) {
        final jsonData = json.decode(utf8.decode(response.bodyBytes));
        if (jsonData is Map && jsonData.containsKey('communes')) {
          final communes = jsonData['communes'] as List;
          wards.value =
              communes.map((e) => Ward.fromJson(e, provinceCode)).toList();
        } else if (jsonData is List) {
          wards.value =
              jsonData.map((e) => Ward.fromJson(e, provinceCode)).toList();
        } else {
          throw Exception('Invalid ward data format');
        }
      } else {
        throw Exception('Failed to load wards: ${response.statusCode}');
      }
    } catch (e) {
      Get.snackbar(
        'Lỗi',
        'Không thể tải danh sách phường/xã: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.shade100,
      );
    }
    isLoadingWards.value = false;
  }

  Future<void> updateMapLocation(String houseNumber) async {
    final address = buildPreviewAddress(houseNumber);
    if (address == "Chưa có thông tin") return;

    isLoadingMap.value = true;
    try {
      final url = Uri.parse(
          "https://nominatim.openstreetmap.org/search?q=$address&format=json&limit=1");
      final res =
          await http.get(url, headers: {"User-Agent": "ShopApp Flutter Demo"});
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data.isNotEmpty) {
          final lat = double.parse(data[0]["lat"]);
          final lon = double.parse(data[0]["lon"]);
          currentLocation.value = LatLng(lat, lon);
        }
      } else {
        print("Lỗi khi geocoding: ${res.statusCode}");
      }
    } catch (e) {
      print("Không thể tìm tọa độ: $e");
    }
    isLoadingMap.value = false;
  }

  String buildPreviewAddress(String houseNumber) {
    List<String> parts = [];
    if (houseNumber.isNotEmpty) parts.add(houseNumber);
    if (selectedWard.value != null) parts.add(selectedWard.value!.name);
    if (selectedProvince.value != null) parts.add(selectedProvince.value!.name);
    return parts.isEmpty ? "Chưa có thông tin" : parts.join(", ");
  }

  bool canConfirm(String houseNumber) {
    return selectedProvince.value != null &&
        selectedWard.value != null &&
        houseNumber.isNotEmpty;
  }

  void debounceMapUpdate(String houseNumber) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (canConfirm(houseNumber)) updateMapLocation(houseNumber);
    });
  }

  @override
  void onClose() {
    _debounce?.cancel();
    super.onClose();
  }
}
