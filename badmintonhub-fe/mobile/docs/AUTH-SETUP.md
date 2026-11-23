# Cấu hình đăng nhập Google và Facebook (app mobile)

Cách đăng nhập do `--dart-define=LOGIN_METHODS` quyết định (mặc định `email,password,google,facebook`):

| Giá trị | Cách đăng nhập |
|---|---|
| `password` | **Email + mật khẩu** (mặc định ở `/login`). Đăng ký xác thực email bằng mã OTP rồi đặt mật khẩu (`/register/password`); "Quên mật khẩu?" → `/forgot-password` |
| `email` | **Mã 6 số qua email** (không mật khẩu): nút "Đăng nhập bằng mã email" trên `/login`, và là bước 1 của đăng ký. Thiếu `password` thì `/login` chỉ có form này |
| `google` · `facebook` | Đăng nhập bằng Google / Facebook (cấu hình bên dưới) |
| `phone` | Số điện thoại + OTP (tắt mặc định) |

Không có Sign in with Apple. Email, mật khẩu và OTP không cần cấu hình gì ở app (backend gửi mail). Tài liệu này hướng dẫn tạo app Facebook, OAuth client Google và nơi đặt từng giá trị.

> **Không commit secret.** Các file thật đều bị gitignore: `android/secrets.properties`, `ios/Flutter/Secrets.xcconfig`, `android/app/google-services.json`, `GoogleService-Info.plist`. Repo chỉ chứa file mẫu `*.example`. Thiếu các file này thì app vẫn build được (dùng giá trị giả), chỉ có nút Google/Facebook báo lỗi khi bấm.

## 1. Tổng quan: giá trị nào nằm ở đâu

| Giá trị | Lấy ở đâu | Phía app | Phía backend (env) |
|---|---|---|---|
| Facebook App ID | Meta for Developers → App settings → Basic | `android/secrets.properties` `FACEBOOK_APP_ID` · `ios/Flutter/Secrets.xcconfig` `FACEBOOK_APP_ID` · `--dart-define=FACEBOOK_APP_ID` | `FACEBOOK_APP_ID` |
| Facebook Client Token | App settings → Advanced → Security → Client token | `secrets.properties` `FACEBOOK_CLIENT_TOKEN` · `Secrets.xcconfig` `FACEBOOK_CLIENT_TOKEN` | — |
| Facebook App Secret | App settings → Basic | **không bao giờ** đưa vào app | `FACEBOOK_APP_SECRET` |
| Google Web client ID (server client id) | Google Cloud → Credentials → OAuth client "Web application" | `--dart-define=GOOGLE_SERVER_CLIENT_ID` | có trong `GOOGLE_CLIENT_ID` |
| Google iOS client ID | OAuth client "iOS" | `Secrets.xcconfig` `GOOGLE_IOS_CLIENT_ID` + `GOOGLE_REVERSED_CLIENT_ID` · `--dart-define=GOOGLE_CLIENT_ID` | có trong `GOOGLE_CLIENT_ID` |
| Google Android client ID | OAuth client "Android" (package + SHA-1) | không cần đưa vào app, chỉ cần tồn tại | có thể thêm vào `GOOGLE_CLIENT_ID` |

Backend `GOOGLE_CLIENT_ID` là **một biến, nhiều client id cách nhau bằng dấu phẩy** (Web/server, iOS, Android). Server chấp nhận `id_token` có `aud` nằm trong danh sách này.

Định danh app hiện tại:
- Android `applicationId`: `com.badmintonhub.badminton_hub` (activity chính `com.badmintonhub.badminton_hub.MainActivity`)
- iOS bundle id: `com.badmintonhub.badmintonHub`

Đổi định danh thì phải cập nhật lại ở Meta và Google Cloud.

## 2. Facebook

### 2.1 Tạo app
1. Vào https://developers.facebook.com/apps → **Create app** → use case **Authenticate and request data from users with Facebook Login**.
2. Trong use case Facebook Login, thêm quyền `public_profile` và `email` (app chỉ xin hai quyền này).
3. **App settings → Basic**: ghi lại **App ID** và **App Secret**; điền Privacy Policy URL, User data deletion và icon (bắt buộc khi chuyển app sang chế độ Live).
4. **App settings → Advanced → Security**: ghi lại **Client token**.
5. Khi còn ở chế độ Development, chỉ tài khoản có vai trò trong app (App roles → Roles / Test users) đăng nhập được.

### 2.2 Nền tảng Android
1. App settings → Basic → **Add platform → Android**.
2. Package name `com.badmintonhub.badminton_hub`, Class name `com.badmintonhub.badminton_hub.MainActivity`.
3. **Key hashes**: thêm hash của mọi khoá ký app (debug của từng máy dev, khoá release, và khoá App Signing của Google Play nếu dùng):
   ```bash
   # debug keystore mặc định (mật khẩu "android")
   keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore -storepass android \
     | openssl sha1 -binary | openssl base64
   # keystore release
   keytool -exportcert -alias <alias> -keystore <file.jks> | openssl sha1 -binary | openssl base64
   ```
   Với Play App Signing: Play Console → Setup → App signing → lấy SHA-1 của "App signing key", rồi đổi sang base64: `echo <SHA1 dạng AA:BB:..> | xxd -r -p | openssl base64`.
4. Android dùng **access token thường** (classic). App không gửi `nonce`. Server kiểm tra token bằng Graph API `debug_token`, cần `FACEBOOK_APP_ID` + `FACEBOOK_APP_SECRET`.

### 2.3 Nền tảng iOS và Limited Login
1. App settings → Basic → **Add platform → iOS**, Bundle ID `com.badmintonhub.badmintonHub`.
2. Trên iOS app dùng **Limited Login** (`LoginTracking.limited`), nên không cần xin quyền App Tracking Transparency:
   - App sinh `rawNonce` ngẫu nhiên (CSPRNG, 32 ký tự), đưa `sha256(rawNonce)` (hex) cho SDK.
   - SDK trả về `authentication_token`, là JWT OIDC do `limited.facebook.com` ký, trong đó claim `nonce` = `sha256(rawNonce)`.
   - App gửi `POST /api/v1/auth/social {provider:"facebook", token:<JWT>, nonce:<rawNonce>}`.
   - Server kiểm tra chữ ký JWT bằng JWKS của Facebook, `aud` = `FACEBOOK_APP_ID` và `nonce` = `sha256(rawNonce)`. Limited Login chỉ cần App ID ở server, không cần App Secret.
   - Nếu người dùng đã cho phép tracking, SDK có thể trả access token thường. Khi đó app không gửi `nonce` và server xử lý như trên Android.
3. Liên kết Facebook từ Cài đặt (`POST /api/v1/me/identities`) theo đúng quy tắc trên.

### 2.4 Đặt giá trị vào app
- **Android**: `cp android/secrets.properties.example android/secrets.properties` rồi điền `FACEBOOK_APP_ID`, `FACEBOOK_CLIENT_TOKEN`. `app/build.gradle.kts` đọc file này (hoặc biến môi trường cùng tên, tiện cho CI) và sinh `@string/facebook_app_id`, `@string/facebook_client_token`, `@string/fb_login_protocol_scheme` (`fb<APP_ID>`). `AndroidManifest.xml` dùng các chuỗi này cho meta-data `com.facebook.sdk.ApplicationId` / `ClientToken` và `CustomTabActivity`.
- **iOS**: `cp ios/Flutter/Secrets.xcconfig.example ios/Flutter/Secrets.xcconfig` rồi điền. `Flutter/Auth.xcconfig` chứa giá trị giả và `#include? "Secrets.xcconfig"` (dấu `?` để build vẫn chạy khi thiếu file). `Info.plist` đọc `$(FACEBOOK_APP_ID)`, `$(FACEBOOK_CLIENT_TOKEN)`, `$(FACEBOOK_DISPLAY_NAME)` và URL scheme `fb$(FACEBOOK_APP_ID)`.
- **Dart**: thêm `--dart-define=FACEBOOK_APP_ID=<APP_ID>` (cùng giá trị). Thiếu giá trị này thì nút Facebook báo "chưa được cấu hình".

## 3. Google

Tạo trong **Google Cloud Console → APIs & Services**, cùng một project (nên dùng project Firebase nếu có):

1. **OAuth consent screen**: tên app, email hỗ trợ, domain; thêm test users khi còn ở chế độ Testing. Scope mặc định (`openid`, `email`, `profile`) là đủ.
2. **Credentials → Create credentials → OAuth client ID**, tạo 3 client:
   - **Web application**: đây là *server client id*. Không cần redirect URI. Truyền vào app bằng `--dart-define=GOOGLE_SERVER_CLIENT_ID=<id>`; trên Android `id_token` sẽ có `aud` = client này.
   - **Android**: package `com.badmintonhub.badminton_hub` + **SHA-1** của khoá ký. Mỗi khoá (debug của từng máy, release, Play App Signing) cần một client Android riêng, hoặc thêm SHA-1 tương ứng. Lấy SHA-1:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     # hoặc
     cd android && ./gradlew signingReport
     ```
     Client Android không cần đưa vào app. Credential Manager chỉ cần nó tồn tại với đúng package + SHA-1, nếu không sẽ báo lỗi `canceled`/`unknown` ngay khi mở hộp thoại.
   - **iOS**: bundle id `com.badmintonhub.badmintonHub`. Ghi lại *Client ID* và *iOS URL scheme* (client id viết ngược, dạng `com.googleusercontent.apps.<...>`).
3. Đặt giá trị vào app:
   - `ios/Flutter/Secrets.xcconfig`: `GOOGLE_IOS_CLIENT_ID` (Info.plist `GIDClientID`) và `GOOGLE_REVERSED_CLIENT_ID` (URL scheme để Google quay lại app).
   - `--dart-define=GOOGLE_CLIENT_ID=<iOS client id>` (dùng trên iOS) và `--dart-define=GOOGLE_SERVER_CLIENT_ID=<Web client id>` (dùng trên Android, và iOS nếu muốn `aud` là client web). `google_sign_in` 7 nhận hai giá trị này qua `GoogleSignIn.instance.initialize(clientId:, serverClientId:)` trong `lib/features/auth/data/social_sign_in.dart`.
   - Android **không cần** `google-services.json`. Nếu sau này thêm Firebase (FCM), đặt file vào `android/app/google-services.json` (đã gitignore). Plugin `com.google.gms.google-services` chỉ được áp dụng khi có file này.
4. Backend: `GOOGLE_CLIENT_ID=<web client id>,<ios client id>[,<android client id>]`.

### Google trên web (Flutter web)
Trên web, `google_sign_in` không mở được hộp thoại bằng code: app hiện **nút chính chủ của Google** (`GoogleWebButton`, `lib/features/auth/presentation/widgets/google_web_button_web.dart`) thay cho nút của app, trên Splash, Đăng nhập, Đăng ký và màn OTP. Bản Android/iOS không bị ảnh hưởng (import có điều kiện).
1. Client **Web application** → *Authorized JavaScript origins*: thêm `http://localhost:8092` và `http://localhost` (thêm domain thật khi deploy). Không cần redirect URI.
2. Chạy: `flutter run -d web-server --web-port 8092 --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>`.
3. Backend: Web client id phải có trong `GOOGLE_CLIENT_ID`.
4. Màn Đăng ký: khi chưa tick đồng ý điều khoản, một lớp trong suốt chặn nút Google và nhắc tick (nút là iframe của Google nên không chặn trực tiếp được).
5. Nút hiện "Getting ready" mãi: sai client id hoặc origin hiện tại chưa có trong *Authorized JavaScript origins*.
6. Liên kết Google trong *Cài đặt → Phương thức đăng nhập* trên web chưa hỗ trợ (vẫn dùng hộp thoại, chỉ có trên app).

## 4. Chạy app

```bash
cd badmintonhub-fe/mobile
flutter run \
  --dart-define=API_BASE_URL=http://<ip-máy-dev>:8010/api/v1 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id> \
  --dart-define=GOOGLE_CLIENT_ID=<ios client id> \
  --dart-define=FACEBOOK_APP_ID=<facebook app id>
```

Các client id và App ID là định danh công khai, không phải secret. Có thể gom vào một file JSON riêng (không commit) rồi dùng `--dart-define-from-file=<file>.json`.

## 5. Backend phải khớp

| Biến env (badmintonhub-be) | Giá trị |
|---|---|
| `GOOGLE_CLIENT_ID` | Danh sách client id Google cách nhau bằng dấu phẩy: Web/server, iOS (và Android nếu muốn) |
| `FACEBOOK_APP_ID` | Đúng App ID đã đặt ở app (`aud` của JWT Limited Login, và dùng khi gọi `debug_token`) |
| `FACEBOOK_APP_SECRET` | App Secret, dùng kiểm tra access token thường (Android). Chỉ đặt ở server |

## 6. Kiểm tra nhanh khi lỗi
- **Facebook Android báo "Invalid key hash"**: thêm key hash trong thông báo lỗi vào mục Android của app Facebook.
- **Facebook iOS không quay lại app**: kiểm tra `Secrets.xcconfig` đã có `FACEBOOK_APP_ID` thật (URL scheme `fb<APP_ID>`), rồi chạy lại `flutter clean` và `pod install`.
- **Server trả `SOCIAL_TOKEN_INVALID` cho Facebook iOS**: thường do `FACEBOOK_APP_ID` ở server khác App ID ở app, hoặc nonce không khớp.
- **Google Android hiện hộp thoại rồi tự đóng**: SHA-1 hoặc package của client Android sai, hoặc thiếu `GOOGLE_SERVER_CLIENT_ID`.
- **Server trả `SOCIAL_TOKEN_INVALID` cho Google**: `aud` của `id_token` không có trong `GOOGLE_CLIENT_ID` ở server.
