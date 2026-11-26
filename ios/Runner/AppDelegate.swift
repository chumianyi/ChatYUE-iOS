import Flutter
import PhotosUI
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChatYUENative") else {
      return
    }
    ChatYUENative.shared.register(messenger: registrar.messenger())
  }
}

final class ChatYUENative: NSObject, PHPickerViewControllerDelegate {
  static let shared = ChatYUENative()

  private var channel: FlutterMethodChannel?
  private var pickerResult: FlutterResult?
  private var glassView: UIVisualEffectView?
  private var glassEnabled = true

  func register(messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "chatyue/native", binaryMessenger: messenger)
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "native", message: "native bridge released", details: nil))
        return
      }
      self.handle(call, result: result)
    }
    channel = ch

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(applicationDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
      self?.installGlassIfNeeded()
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "appDir":
      result(applicationSupportDirectory())
    case "deviceInfo":
      result(deviceInfo())
    case "liquidGlassAvailable":
      if #available(iOS 26.0, *) {
        result(true)
      } else {
        result(false)
      }
    case "pickImage":
      pickImage(result: result)
    case "openUrl":
      guard let raw = args?["url"] as? String, let url = URL(string: raw) else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { ok in result(ok) }
    case "setGlassBackground":
      let enabled = args?["enabled"] as? Bool ?? true
      glassEnabled = enabled
      if enabled {
        installGlassIfNeeded()
      } else {
        glassView?.removeFromSuperview()
        glassView = nil
      }
      result(nil)
    case "haptic":
      let style = args?["style"] as? String ?? "light"
      let generator: UIImpactFeedbackGenerator
      if style == "medium" {
        generator = UIImpactFeedbackGenerator(style: .medium)
      } else if style == "heavy" {
        generator = UIImpactFeedbackGenerator(style: .heavy)
      } else {
        generator = UIImpactFeedbackGenerator(style: .light)
      }
      generator.prepare()
      generator.impactOccurred()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func applicationSupportDirectory() -> String {
    let fm = FileManager.default
    let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = base.appendingPathComponent("ChatYUE", isDirectory: true)
    if !fm.fileExists(atPath: dir.path) {
      try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
    }
    return dir.path
  }

  private func deviceInfo() -> [String: Any] {
    var system = utsname()
    uname(&system)
    let machine = withUnsafePointer(to: &system.machine) { ptr in
      ptr.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
    }
    return [
      "model": UIDevice.current.model,
      "name": UIDevice.current.name,
      "systemVersion": UIDevice.current.systemVersion,
      "machine": machine,
      "identifier": UIDevice.current.identifierForVendor?.uuidString ?? "",
      "locale": Locale.current.identifier,
    ]
  }

  private func keyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    for scene in scenes {
      if let key = scene.windows.first(where: { $0.isKeyWindow }) { return key }
    }
    return scenes.first?.windows.first
  }

  private func topViewController() -> UIViewController? {
    guard let root = keyWindow()?.rootViewController else { return nil }
    var vc: UIViewController = root
    while let presented = vc.presentedViewController {
      vc = presented
    }
    return vc
  }

  private func installGlassIfNeeded() {
    guard glassEnabled, let window = keyWindow(), let root = window.rootViewController else {
      return
    }
    let target = root.view!
    target.backgroundColor = .clear
    if let flutter = root as? FlutterViewController {
      flutter.view.isOpaque = false
      flutter.view.backgroundColor = .clear
    }
    if let existing = glassView, existing.superview === target { return }
    glassView?.removeFromSuperview()

    let effect: UIVisualEffect
    if #available(iOS 26.0, *) {
      if let cls = NSClassFromString("UIGlassEffect") as? NSObject.Type,
         let obj = cls.init() as? UIVisualEffect {
        effect = obj
      } else {
        effect = UIBlurEffect(style: .systemUltraThinMaterial)
      }
    } else {
      effect = UIBlurEffect(style: .systemUltraThinMaterial)
    }

    let view = UIVisualEffectView(effect: effect)
    view.frame = target.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.isUserInteractionEnabled = false
    view.alpha = 1.0
    target.insertSubview(view, at: 0)
    glassView = view
  }

  @objc private func applicationDidBecomeActive() {
    if glassEnabled { installGlassIfNeeded() }
  }

  private func pickImage(result: @escaping FlutterResult) {
    guard pickerResult == nil else {
      result(FlutterError(code: "busy", message: "图片选择器已经打开", details: nil))
      return
    }
    guard let presenter = topViewController() else {
      result(FlutterError(code: "no_window", message: "没有可用窗口", details: nil))
      return
    }
    var config = PHPickerConfiguration(photoLibrary: .shared())
    config.filter = .images
    config.selectionLimit = 1
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    pickerResult = result
    presenter.present(picker, animated: true)
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let result = pickerResult else { return }
    pickerResult = nil
    guard let provider = results.first?.itemProvider, provider.canLoadObject(ofClass: UIImage.self) else {
      result(nil)
      return
    }
    provider.loadObject(ofClass: UIImage.self) { object, _ in
      DispatchQueue.main.async {
        guard let image = object as? UIImage,
              let data = image.jpegData(compressionQuality: 0.88) else {
          result(nil)
          return
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("chatyue_pick", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        let url = dir.appendingPathComponent(UUID().uuidString + ".jpg")
        do {
          try data.write(to: url)
          result(url.path)
        } catch {
          result(nil)
        }
      }
    }
  }
}
