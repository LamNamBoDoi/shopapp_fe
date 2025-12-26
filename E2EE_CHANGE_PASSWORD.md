# 🔐 E2EE Change Password Feature

## 📋 Tổng Quan

Chức năng đổi mật khẩu với **automatic E2EE key re-encryption** để đảm bảo user vẫn có thể đọc được encrypted messages sau khi đổi password.

---

## ✅ Đã Implement

### 1. **E2eeApiService** (`lib/data/service/e2ee_api_service.dart`)

#### Method: `changePassword()`
```dart
Future<bool> changePassword({
  required String oldPassword,
  required String newPassword,
  required List<String> conversationIds,
})
```

**Flow:**
1. Lấy tất cả encrypted conversation keys từ server
2. Decrypt mỗi key với **old password**
3. Re-encrypt mỗi key với **new password**
4. Gửi re-encrypted keys lên server
5. Server update password và keys

#### Method: `getAllConversationIds()`
```dart
Future<List<String>> getAllConversationIds()
```

**Purpose:** Lấy danh sách tất cả conversations của user để re-encrypt

---

### 2. **UserController** (`lib/controller/user_controller.dart`)

#### Method: `changePassword()`
```dart
Future<int> changePassword({
  required String oldPassword,
  required String newPassword,
})
```

**Usage:**
```dart
final userController = Get.find<UserController>();

final result = await userController.changePassword(
  oldPassword: 'old123',
  newPassword: 'new456',
);

if (result == 200) {
  print('✅ Success');
} else {
  print('❌ Failed');
}
```

---

### 3. **AppConstants** (`lib/utils/app_constants.dart`)

Thêm 2 constants:
```dart
static const String CHANGE_PASSWORD = "/users/change-password";
static const String GET_CONVERSATIONS = "/chats/conversations";
```

---

### 4. **UI Example** (`lib/screen/settings/change_password_screen.dart`)

Full-featured change password screen với:
- ✅ Form validation
- ✅ Password visibility toggle
- ✅ Loading indicator
- ✅ E2EE info card
- ✅ Security information
- ✅ Success/error snackbars

**Usage:**
```dart
// Navigate to change password screen
Get.to(() => const ChangePasswordScreen());
```

---

## 🔄 Flow Diagram

```
User enters passwords
       ↓
UserController.changePassword()
       ↓
E2eeApiService.getAllConversationIds()
       ↓
Get: ['room_1', 'room_2', 'room_3']
       ↓
For each conversation:
  ├─ Get encrypted backup from server
  ├─ Decrypt with OLD password
  ├─ Re-encrypt with NEW password
  └─ Store in map
       ↓
Send to server:
{
  oldPassword: "old123",
  newPassword: "new456",
  reEncryptedBackups: {
    "room_1": "encrypted_key_1",
    "room_2": "encrypted_key_2",
    "room_3": "encrypted_key_3"
  }
}
       ↓
Server:
  ├─ Verify old password
  ├─ Update password
  └─ Update all conversation key backups
       ↓
✅ Done! User can still read old messages
```

---

## 🔒 Security Analysis

### ✅ **Secure Points:**

1. **Old password verification**
   - Server kiểm tra old password trước khi accept change

2. **Client-side re-encryption**
   - Keys được decrypt/re-encrypt trên client
   - Server KHÔNG BAO GIỜ thấy plaintext keys

3. **Atomic operation**
   - Nếu re-encryption fail → password không đổi
   - All-or-nothing approach

4. **No data loss**
   - Tất cả encrypted messages vẫn readable sau khi đổi password

### ⚠️ **Important Notes:**

1. **User PHẢI nhớ old password**
   - Nếu quên old password → không thể re-encrypt keys
   - Có thể mất access vào old encrypted messages

2. **Network required**
   - Cần internet để lấy encrypted backups từ server
   - Offline change password sẽ fail

3. **Performance**
   - Nếu có nhiều conversations → process có thể mất vài giây
   - UI hiển thị loading indicator

---

## 🧪 Testing

### Test Case 1: Successful Password Change
```dart
// Setup
final oldPassword = 'old123';
final newPassword = 'new456';

// Execute
final result = await userController.changePassword(
  oldPassword: oldPassword,
  newPassword: newPassword,
);

// Verify
expect(result, 200);
// Check: Can still decrypt old messages
```

### Test Case 2: Wrong Old Password
```dart
final result = await userController.changePassword(
  oldPassword: 'wrong',
  newPassword: 'new456',
);

expect(result, 400); // Failed
```

### Test Case 3: No Conversations
```dart
// User has no conversations
final result = await userController.changePassword(
  oldPassword: 'old123',
  newPassword: 'new456',
);

expect(result, 200); // Still success
```

---

## 📝 Backend Requirements

Backend cần implement 2 endpoints:

### 1. GET `/api/chats/conversations`
**Response:**
```json
{
  "payload": [
    { "id": 1, "customerId": 5, "adminId": 3 },
    { "id": 2, "customerId": 5, "adminId": 3 }
  ]
}
```

### 2. POST `/api/users/change-password`
**Request:**
```json
{
  "oldPassword": "old123",
  "newPassword": "new456",
  "reEncryptedBackups": {
    "room_1": "base64_encrypted_key_1",
    "room_2": "base64_encrypted_key_2"
  }
}
```

**Response:**
```json
{
  "success": true,
  "message": "Password changed successfully"
}
```

**Backend Logic:**
1. Verify old password
2. Hash new password
3. Update user password
4. Update all conversation key backups in `reEncryptedBackups`
5. Return success

---

## 🎯 Usage Example

### In Settings Screen:

```dart
class SettingsScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Settings')),
      body: ListView(
        children: [
          // ... other settings ...
          
          ListTile(
            leading: Icon(Icons.lock),
            title: Text('Change Password'),
            subtitle: Text('Update your password securely'),
            trailing: Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => const ChangePasswordScreen());
            },
          ),
          
          // ... other settings ...
        ],
      ),
    );
  }
}
```

---

## ✅ Checklist

- [x] E2eeApiService.changePassword() implemented
- [x] E2eeApiService.getAllConversationIds() implemented
- [x] UserController.changePassword() implemented
- [x] AppConstants updated
- [x] UI screen created
- [ ] Backend endpoints implemented
- [ ] Testing completed
- [ ] Documentation updated

---

## 🚀 Next Steps

1. **Backend Implementation**
   - Implement 2 API endpoints
   - Test với Postman

2. **Integration Testing**
   - Test full flow từ UI → Backend
   - Verify encrypted messages vẫn readable

3. **Error Handling**
   - Handle network errors
   - Handle wrong password
   - Handle partial re-encryption failures

4. **UI Polish**
   - Add password strength indicator
   - Add confirmation dialog
   - Improve loading UX

---

## 📞 Support

Nếu gặp vấn đề:
1. Check console logs
2. Verify E2EE services đã initialize
3. Check backend API responses
4. Review error messages

**Good luck! 🎉**
