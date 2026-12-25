import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var didSecureWindow = false
  private let recordingBlocker = ScreenRecordingBlockerView()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleCaptureChange),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
    secureWindowIfNeeded()
    handleCaptureChange()
    return ok
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    secureWindowIfNeeded()
    handleCaptureChange()
  }

  @objc private func handleCaptureChange() {
    if UIScreen.main.isCaptured {
      recordingBlocker.show(on: window)
    } else {
      recordingBlocker.hide()
    }
  }

  /// Blanks screenshots and recordings of the app window (secure text field).
  private func secureWindowIfNeeded() {
    guard let window, !didSecureWindow else {
      return
    }

    let field = UITextField()
    field.isSecureTextEntry = true
    field.isUserInteractionEnabled = false
    field.translatesAutoresizingMaskIntoConstraints = false
    window.addSubview(field)
    NSLayoutConstraint.activate([
      field.centerXAnchor.constraint(equalTo: window.centerXAnchor),
      field.centerYAnchor.constraint(equalTo: window.centerYAnchor),
      field.widthAnchor.constraint(equalToConstant: 0),
      field.heightAnchor.constraint(equalToConstant: 0),
    ])
    window.layer.superlayer?.addSublayer(field.layer)
    field.layer.sublayers?.last?.addSublayer(window.layer)
    didSecureWindow = true
  }
}

private final class ScreenRecordingBlockerView: UIView {
  private let message = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .black
    autoresizingMask = [.flexibleWidth, .flexibleHeight]
    isUserInteractionEnabled = true

    message.text = "Screen recording is not allowed"
    message.textColor = .white
    message.font = .systemFont(ofSize: 17, weight: .semibold)
    message.textAlignment = .center
    message.numberOfLines = 0
    message.translatesAutoresizingMaskIntoConstraints = false
    addSubview(message)
    NSLayoutConstraint.activate([
      message.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
      message.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
      message.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func show(on window: UIWindow?) {
    guard let window else {
      return
    }
    frame = window.bounds
    if superview !== window {
      window.addSubview(self)
    }
    window.bringSubviewToFront(self)
  }

  func hide() {
    removeFromSuperview()
  }
}
