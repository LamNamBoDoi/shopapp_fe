import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shopapp_v1/controller/address_controller.dart';
import 'package:shopapp_v1/data/model/body/address.dart';

class AddressPickerScreen extends StatelessWidget {
  final AddressData? initialAddress;

  const AddressPickerScreen({super.key, this.initialAddress});

  @override
  Widget build(BuildContext context) {
    // Initialize controller and pass initialAddress
    final AddressController controller = Get.put(AddressController());
    controller.initialize(initialAddress);

    // Text controller for house number
    final houseCtl =
        TextEditingController(text: initialAddress?.houseNumber ?? '');
    houseCtl.addListener(() {
      controller.debounceMapUpdate(houseCtl.text);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text("Chọn địa chỉ"),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 1,
      ),
      body: Obx(() => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chọn Tỉnh/TP, sau đó chọn Phường/Xã, nhập số nhà để xem vị trí.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Dropdown tỉnh
                buildDropdown<Province>(
                  label: "Tỉnh / Thành phố",
                  value: controller.selectedProvince.value,
                  items: controller.provinces,
                  isLoading: controller.isLoadingProvinces.value,
                  onChanged: (Province? value) {
                    controller.selectedProvince.value = value;
                    controller.selectedWard.value = null;
                    if (value != null) {
                      controller.getWards(value.code);
                    }
                  },
                  itemLabel: (p) => p.name,
                ),
                const SizedBox(height: 12),

                // Dropdown phường
                buildDropdown<Ward>(
                  label: "Phường / Xã",
                  value: controller.selectedWard.value,
                  items: controller.wards,
                  isLoading: controller.isLoadingWards.value,
                  enabled: controller.selectedProvince.value != null,
                  onChanged: (Ward? value) {
                    controller.selectedWard.value = value;
                    if (controller.canConfirm(houseCtl.text)) {
                      controller.updateMapLocation(houseCtl.text);
                    }
                  },
                  itemLabel: (w) => w.name,
                ),
                const SizedBox(height: 12),

                // Ô nhập số nhà
                TextField(
                  controller: houseCtl,
                  decoration: InputDecoration(
                    labelText: "Số nhà, tên đường",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                    prefixIcon: const Icon(Icons.home),
                  ),
                ),
                const SizedBox(height: 24),

                // Xem trước địa chỉ
                if (controller.selectedProvince.value != null ||
                    controller.selectedWard.value != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Xem trước địa chỉ:',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          controller.buildPreviewAddress(houseCtl.text),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Bản đồ
                if (controller.isLoadingMap.value)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (controller.currentLocation.value != null)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    height: 250,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: controller.currentLocation.value!,
                        initialZoom: 15,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.shopapp_v1',
                        ),
                        MarkerLayer(markers: [
                          Marker(
                            point: controller.currentLocation.value!,
                            width: 40,
                            height: 40,
                            child: const Icon(Icons.location_pin,
                                color: Colors.red, size: 40),
                          ),
                        ]),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                // Button xác nhận
                ElevatedButton.icon(
                  onPressed: controller.canConfirm(houseCtl.text)
                      ? () {
                          String fullAddress =
                              "${houseCtl.text}, ${controller.selectedWard.value!.name}, ${controller.selectedProvince.value!.name}";
                          Get.back(result: fullAddress);
                        }
                      : null,
                  icon: const Icon(Icons.check),
                  label: const Text("Xác nhận"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 40, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          )),
    );
  }

  Widget buildDropdown<T>({
    required String label,
    required T? value,
    required List<T> items,
    required bool isLoading,
    bool enabled = true,
    required ValueChanged<T?> onChanged,
    required String Function(T) itemLabel,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
      items: isLoading
          ? null
          : items
              .map((item) => DropdownMenuItem<T>(
                    value: item,
                    child: Text(
                      itemLabel(item),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ))
              .toList(),
      onChanged: enabled ? onChanged : null,
      hint: isLoading
          ? const Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text("Đang tải..."),
              ],
            )
          : Text("Chọn $label"),
      isExpanded: true,
    );
  }
}
