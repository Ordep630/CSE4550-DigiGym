import Darwin
import Flutter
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

    let channel = FlutterMethodChannel(
      name: "digigym/device_layout",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    if #available(iOS 27.1, *) {
      FlutterEventChannel(
        name: "digigym/duo_navigation_regions",
        binaryMessenger: engineBridge.applicationRegistrar.messenger()
      ).setStreamHandler(DuoNavigationRegionsStream())
    }
    channel.setMethodCallHandler { call, result in
      guard call.method == "hardwareModel" else {
        result(FlutterMethodNotImplemented)
        return
      }
      #if targetEnvironment(simulator)
      result(ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"])
      #else
      var hardware = utsname()
      guard uname(&hardware) == 0 else {
        result(nil)
        return
      }
      result(withUnsafeBytes(of: hardware.machine) { machine in
        String(decoding: machine.prefix { $0 != 0 }, as: UTF8.self)
      })
      #endif
    }
  }
}

@available(iOS 27.1, *)
private final class DuoNavigationRegionsStream: NSObject, FlutterStreamHandler {
  private var observer: DuoNavigationRegionsView?

  func onListen(
    withArguments arguments: Any?, eventSink: @escaping FlutterEventSink
  ) -> FlutterError? {
    // This channel uses Flutter's default platform-thread task queue.
    MainActor.assumeIsolated {
      observer?.removeFromSuperview()
      observer = nil
      let windows = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows)
      let flutterWindows = windows.filter { $0.rootViewController is FlutterViewController }
      guard let window = flutterWindows.first(where: \.isKeyWindow) ??
        flutterWindows.first(where: { !$0.isHidden }),
        let view = window.rootViewController?.viewIfLoaded else {
        eventSink(nil)
        return nil
      }

      let viewObserver = DuoNavigationRegionsView(frame: view.bounds)
      viewObserver.onChange = eventSink
      viewObserver.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      viewObserver.isUserInteractionEnabled = false
      viewObserver.accessibilityElementsHidden = true
      view.addSubview(viewObserver)
      viewObserver.registerForTraitChanges(
        UITraitCollection.systemTraitsAffectingVerticalBarEdge + [UITraitLayoutDirection.self]
      ) { (view: DuoNavigationRegionsView, _) in
        view.setNeedsUpdateConstraints()
      }
      viewObserver.setNeedsUpdateConstraints()
      observer = viewObserver
      return nil
    }
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    MainActor.assumeIsolated {
      observer?.removeFromSuperview()
      observer = nil
      return nil
    }
  }
}

@available(iOS 27.1, *)
private final class DuoNavigationRegionsView: UIView {
  var onChange: FlutterEventSink?
  private var lastGeometry: [Double]?

  override func updateConstraints() {
    super.updateConstraints()
    publishGeometry()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    publishGeometry()
  }

  override func safeAreaInsetsDidChange() {
    super.safeAreaInsetsDidChange()
    setNeedsUpdateConstraints()
  }

  private func publishGeometry() {
    guard window != nil, bounds.width > 0, bounds.height > 0 else { return }
    let occlusions = reservedRegions(kind: .occlusion, options: .includeInactive).map(\.frame)
    let divisions = reservedRegions(kind: .division).map(\.frame)
    let insets = safeAreaInsets
    let isRTL = effectiveUserInterfaceLayoutDirection == .rightToLeft
    let edge: Double
    switch traitCollection.verticalBarEdge {
    case .leading: edge = isRTL ? 2 : 1
    case .trailing: edge = isRTL ? 1 : 2
    default: edge = 0
    }
    // On Duo, UIKit uses compact width on the outer display and regular
    // width on the inner display, regardless of orientation.
    let display: Double
    switch traitCollection.horizontalSizeClass {
    case .compact: display = 1
    case .regular: display = 2
    default: display = 0
    }
    // Header: logical size, safe area, physical edge, display, occlusion count.
    // Each following rectangle is in the same window coordinate space.
    var geometry = [
      Double(bounds.width), Double(bounds.height),
      Double(insets.left), Double(insets.top), Double(insets.right), Double(insets.bottom),
      edge, display, Double(occlusions.count)
    ]
    for rect in occlusions + divisions {
      geometry += [Double(rect.minX), Double(rect.minY), Double(rect.width), Double(rect.height)]
    }
    guard lastGeometry != geometry else { return }
    lastGeometry = geometry
    onChange?(geometry)
  }
}
