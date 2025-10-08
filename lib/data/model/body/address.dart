class Province {
  final String code;
  final String name;
  final String administrativeLevel;
  final String? decree;
  final String? englishName;

  Province({
    required this.code,
    required this.name,
    required this.administrativeLevel,
    this.decree,
    this.englishName,
  });

  factory Province.fromJson(Map<String, dynamic> json) {
    return Province(
      code: json['code']?.toString() ?? '',
      name: (json['name']?.toString() ?? '').trim(),
      administrativeLevel: json['administrativeLevel']?.toString() ?? '',
      decree: json['decree']?.toString(),
      englishName: json['englishName']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'name': name,
      'administrativeLevel': administrativeLevel,
      'decree': decree,
      'englishName': englishName,
    };
  }

  String get fullName {
    if (administrativeLevel.isNotEmpty) {
      return '$administrativeLevel $name';
    }
    return name;
  }
}

class Ward {
  final String code;
  final String name;
  final String administrativeLevel;
  final String provinceCode;

  Ward({
    required this.code,
    required this.name,
    required this.administrativeLevel,
    required this.provinceCode,
  });

  factory Ward.fromJson(Map<String, dynamic> json, String provinceCode) {
    return Ward(
      code: json['code']?.toString() ?? '',
      name: (json['name']?.toString() ?? '').trim().replaceAll('\n', ' '),
      administrativeLevel: json['administrativeLevel']?.toString() ?? '',
      provinceCode: provinceCode,
    );
  }
}

// Model để truyền địa chỉ hiện tại
class AddressData {
  final String? houseNumber;
  final String? wardName;
  final String? provinceName;
  final String? provinceCode;
  final String? wardCode;

  AddressData({
    this.houseNumber,
    this.wardName,
    this.provinceName,
    this.provinceCode,
    this.wardCode,
  });

  // Parse từ chuỗi địa chỉ đầy đủ
  factory AddressData.fromFullAddress(String fullAddress) {
    // Tách địa chỉ: "Số nhà, Phường/Xã, Tỉnh/TP"
    final parts = fullAddress.split(',').map((e) => e.trim()).toList();

    return AddressData(
      houseNumber: parts.isNotEmpty ? parts[0] : null,
      wardName: parts.length > 1 ? parts[1] : null,
      provinceName: parts.length > 2 ? parts[2] : null,
    );
  }
}
