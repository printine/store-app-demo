<p align="center"><img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="96" alt="Printine app icon"></p>
<h1 align="center">Printine</h1>
<p align="center">A Flutter shopping app for custom printed products, for iPhone and Android.</p>

Printine lets shoppers pick a product, add their own text or pictures, preview the result, and order it.

## Screenshots

| Home | Shop | Product | Design editor |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/en/home.png" width="200" alt="Home screen"> | <img src="docs/screenshots/en/shop.png" width="200" alt="Shop screen"> | <img src="docs/screenshots/en/product.png" width="200" alt="Product screen with a customized hat"> | <img src="docs/screenshots/en/editor.png" width="200" alt="Design editor"> |

## Features

- **Shop:** browse by category, filter by type and price, and sort.
- **Three ways to buy:**
  - *Ready to buy:* order the product as it is.
  - *Easy customize:* change set text, fonts, colors, or pictures and see a preview.
  - *Full custom:* build your own design in the editor.
- **Bag and checkout:** works for guests and signed-in shoppers, with shipping quotes and Stripe payment in the browser.
- **Orders:** view order details and tracking. Guests can look up an order.
- **Account:** register, sign in, edit your profile, save addresses, change your password, or delete your account.

## Built with

| Part | Tool |
| --- | --- |
| App | Flutter 3.24.5, Dart 3.5.4 |
| Pages and state | GetX |
| Network | Dio |
| Local data | GetStorage; login data uses iOS Keychain or Android Keystore |
| Design editor | `@printine/pod-editor` (React, built with Vite) inside a WebView |

## Get started

### You need

- Flutter 3.24.5
- Node.js 22.12 or newer
- **iPhone:** a Mac with Xcode and CocoaPods; iOS 13 or newer
- **Android:** Android SDK 36 and NDK 27.0.12077973; Android 7.0 (API 24) or newer

### Run the app

```sh
git clone https://github.com/printine/store-app-demo.git
cd store-app-demo
npm ci --prefix tools/pod-web
flutter pub get
node tool/flutter_with_pod.mjs run
```

The last command builds the design editor and then starts the app. The editor files in `assets/pod/` are not in Git, so you must build them once before using plain `flutter run`.

## Use your own server

The app uses `https://demo.printine.dev` by default. The server code is not in this repository. To use your own compatible server:

```sh
node tool/flutter_with_pod.mjs run --dart-define=PRINTINE_API_BASE_URL=https://shop.example.com
```

The address must start with `https://` and have no path. The API paths are listed in [`api_endpoints.dart`](lib/app/core/config/api_endpoints.dart).

For Android payment returns, also replace `demo.printine.dev` in `AndroidManifest.xml` and `MainActivity.kt`. To publish your own app, replace the app ID `com.printine.index` in the iOS, Android, and Dart code too.

## Build a release

**Android:** copy `android/key.properties.example` to `android/key.properties`, fill in your signing key details, then run:

```sh
node tool/flutter_with_pod.mjs build appbundle
```

Never commit your signing key or passwords.

**iPhone:** run `npm run build --prefix tools/pod-web`, then open `ios/Runner.xcworkspace` in Xcode. Choose your team and app ID, set Version and Build, and choose **Product → Archive**.

## Test

Build the editor first, then run:

```sh
npm run build --prefix tools/pod-web
flutter analyze
flutter test
npm test --prefix tools/pod-web
```

## Project layout

```text
lib/app/
  core/          Network, storage, payment, and editor code
  data/          Data models and server calls
  modules/       Screens, grouped by feature
  routes/        Page addresses
  shared/        Reusable parts of the interface
  theme/         Colors, fonts, and layout
  translations/  English and Chinese text
tools/pod-web/   Design editor source
tool/            Build helper
test/            Tests
```

## License

[Apache License 2.0](LICENSE)
