import Flutter
import UIKit
import Security
import SafariServices
import AuthenticationServices

@main
@objc class AppDelegate: FlutterAppDelegate, SFSafariViewControllerDelegate, ASWebAuthenticationPresentationContextProviding {
  private let sessionQueue = DispatchQueue(label: "dev.printine.session-store")
  private var paymentChannel: FlutterMethodChannel?
  private var paymentBrowser: SFSafariViewController?
  private var paymentRequestId: String?
  private var paymentSession: ASWebAuthenticationSession?
  private var pendingPaymentReturn: String?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL, isPaymentReturn(url) {
      pendingPaymentReturn = url.absoluteString
    }
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let payments = FlutterMethodChannel(
        name: "dev.printine/payment_browser", binaryMessenger: controller.binaryMessenger)
      paymentChannel = payments
      payments.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(FlutterError(code: "unavailable", message: nil, details: nil)); return
        }
        if call.method == "takeReturn" {
          result(self.pendingPaymentReturn)
          self.pendingPaymentReturn = nil
          return
        }
        guard let args = call.arguments as? [String: Any],
          let requestId = args["requestId"] as? String else {
          result(FlutterError(code: "invalid_request", message: nil, details: nil)); return
        }
        if call.method == "isForeground" {
          result(self.paymentRequestId == requestId &&
            (self.paymentSession != nil ||
              self.paymentBrowser?.viewIfLoaded?.window != nil && self.paymentBrowser?.isBeingDismissed != true) &&
            UIApplication.shared.applicationState == .active)
          return
        }
        if call.method == "close" {
          if self.paymentRequestId == requestId { self.finishPaymentBrowser() }
          result(nil); return
        }
        guard call.method == "open", let text = args["url"] as? String,
          text.utf8.count <= 3000, let url = URL(string: text),
          url.scheme == "https", url.host == "checkout.stripe.com",
          url.user == nil, url.password == nil, url.port == nil || url.port == 443,
          self.paymentBrowser == nil, self.paymentSession == nil else {
          result(FlutterError(code: "invalid_request", message: nil, details: nil)); return
        }
        if args["appReturn"] as? Bool == true {
          let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "com.printine.index") { [weak self] callback, _ in
            guard let self = self, self.paymentRequestId == requestId else { return }
            self.paymentSession = nil
            self.paymentRequestId = nil
            if let callback = callback {
              self.pendingPaymentReturn = callback.absoluteString
              self.paymentChannel?.invokeMethod("returned", arguments: ["url": callback.absoluteString, "requestId": requestId])
            } else {
              self.paymentChannel?.invokeMethod("closed", arguments: ["requestId": requestId])
            }
          }
          session.presentationContextProvider = self
          session.prefersEphemeralWebBrowserSession = true
          self.paymentSession = session
          self.paymentRequestId = requestId
          guard session.start() else {
            self.paymentSession = nil
            self.paymentRequestId = nil
            result(FlutterError(code: "unavailable", message: nil, details: nil)); return
          }
          result(nil); return
        }
        var presenter: UIViewController = controller
        while let presented = presenter.presentedViewController { presenter = presented }
        let browser = SFSafariViewController(url: url)
        browser.modalPresentationStyle = .fullScreen
        browser.delegate = self
        self.paymentBrowser = browser
        self.paymentRequestId = requestId
        presenter.present(browser, animated: true)
        result(nil)
      }
      let channel = FlutterMethodChannel(
        name: "dev.printine/session_store", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else { return }
        guard ["read", "write", "delete"].contains(call.method),
          let args = call.arguments as? [String: Any],
          let scope = args["scope"] as? String, !scope.isEmpty, scope.count <= 512
        else {
          result(FlutterError(code: "invalid_request", message: nil, details: nil))
          return
        }
        self.sessionQueue.async {
          let service = (Bundle.main.bundleIdentifier ?? "com.printine.index") + ".sessions.v1"
          let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: scope,
          ]
          // Keychain survives uninstall. A fresh installation must not inherit
          // credentials from an earlier installation of the same bundle.
          let marker = "session-store-installed-v1"
          if !UserDefaults.standard.bool(forKey: marker) {
            let status = SecItemDelete([
              kSecClass as String: kSecClassGenericPassword,
              kSecAttrService as String: service,
            ] as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
              DispatchQueue.main.async {
                result(FlutterError(code: "secure_store_unavailable", message: nil, details: nil))
              }
              return
            }
            UserDefaults.standard.set(true, forKey: marker)
          }
          var status: OSStatus = errSecSuccess
          var value: String? = nil
          switch call.method {
          case "read":
            var query = base
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            status = SecItemCopyMatching(query as CFDictionary, &item)
            if status == errSecSuccess, let data = item as? Data {
              value = String(data: data, encoding: .utf8)
              if value == nil { status = errSecDecode }
            }
          case "write":
            guard let text = args["value"] as? String, text.utf8.count <= 4096 else {
              DispatchQueue.main.async {
                result(FlutterError(code: "invalid_request", message: nil, details: nil))
              }
              return
            }
            let attributes: [String: Any] = [
              kSecValueData as String: Data(text.utf8),
              kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            ]
            status = SecItemUpdate(base as CFDictionary, attributes as CFDictionary)
            if status == errSecItemNotFound {
              status = SecItemAdd(base.merging(attributes) { _, new in new } as CFDictionary, nil)
            }
          default:
            status = SecItemDelete(base as CFDictionary)
          }
          DispatchQueue.main.async {
            if status == errSecSuccess || (status == errSecItemNotFound && call.method != "write") {
              result(value)
            } else {
              result(FlutterError(code: "secure_store_unavailable", message: nil, details: nil))
            }
          }
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
    if controller === paymentBrowser { finishPaymentBrowser() }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    return window ?? ASPresentationAnchor()
  }

  private func isPaymentReturn(_ url: URL) -> Bool {
    return url.absoluteString.utf8.count <= 2048 && url.scheme == "com.printine.index" &&
      url.host == "checkout" && ["/success", "/cancel"].contains(url.path) &&
      url.user == nil && url.password == nil && url.port == nil && url.fragment == nil
  }

  override func application(_ app: UIApplication, open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if isPaymentReturn(url) {
      pendingPaymentReturn = url.absoluteString
      paymentChannel?.invokeMethod("returned", arguments: ["url": url.absoluteString])
      return true
    }
    return super.application(app, open: url, options: options)
  }

  private func finishPaymentBrowser() {
    guard let requestId = paymentRequestId else { return }
    let browser = paymentBrowser
    let session = paymentSession
    paymentBrowser = nil
    paymentSession = nil
    paymentRequestId = nil
    session?.cancel()
    let closed: () -> Void = { [weak self] in
      self?.paymentChannel?.invokeMethod("closed", arguments: ["requestId": requestId])
    }
    if let browser = browser { browser.dismiss(animated: true, completion: closed) }
    else { closed() }
  }
}
