import AVFoundation
import Flutter
import MediaPlayer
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
    volumeKeyNavigation.attach(to: engineBridge.pluginRegistry)
  }

  private let volumeKeyNavigation = VolumeKeyNavigationHandler()
}

/// Bridges the hardware volume buttons to Dart for the reader's "Volume key
/// navigation" preference — see `lib/core/platform/volume_key_channel.dart`.
///
/// iOS gives third-party apps no direct key-event API for the volume
/// buttons (unlike Android's `dispatchKeyEvent`). The only way an app
/// outside a camera-capture session can observe a press is the long-standing
/// community technique this class implements: watch
/// `AVAudioSession.outputVolume` change and immediately snap the system
/// volume back to where it was, using a hidden `MPVolumeView`'s slider — the
/// one documented way to *set* system volume without `MPMusicPlayerController`.
///
/// ### What this cannot do
/// The system's own volume HUD still flashes briefly on each press; nothing
/// in the public SDK can suppress it outright. And this is a workaround, not
/// a sanctioned API — Apple has no public "volume button as a generic
/// input" entry point for apps that are not doing camera capture, so this
/// should be exercised on a real device (and weighed against App Store
/// review risk) before shipping, not trusted on the strength of the code
/// alone.
final class VolumeKeyNavigationHandler: NSObject {
  private static let channelName = "app.quran_app/volume_keys"
  private static let volumeKeyPath = "outputVolume"

  private var channel: FlutterMethodChannel?
  private var enabled = false
  private var observing = false

  /// The last volume this class itself set, so the KVO callback that
  /// snapping the slider back triggers is not misread as a second, genuine
  /// press.
  private var lastKnownVolume: Float = AVAudioSession.sharedInstance().outputVolume

  /// A view that is never actually shown — `MPVolumeView` is the only public
  /// way to move the system volume slider by hand, and it has to be in a
  /// window to work at all, so it is pinned off-screen instead of hidden
  /// (hidden views do not lay out, and an unlaid-out slider has no effect).
  private lazy var volumeView: MPVolumeView = {
    let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
    view.alpha = 0.0001
    view.isUserInteractionEnabled = false
    return view
  }()

  private var volumeSlider: UISlider? {
    volumeView.subviews.first { $0 is UISlider } as? UISlider
  }

  func attach(to registry: FlutterPluginRegistry) {
    let registrar = registry.registrar(forPlugin: "VolumeKeyNavigation")
    let channel = FlutterMethodChannel(
      name: Self.channelName, binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return }
      switch call.method {
      case "setEnabled":
        self.setEnabled((call.arguments as? Bool) ?? false)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  private func setEnabled(_ enabled: Bool) {
    if self.enabled == enabled { return }
    self.enabled = enabled
    if enabled {
      startObserving()
    } else {
      stopObserving()
    }
  }

  private func startObserving() {
    guard !observing else { return }
    // `.ambient` mixes with (rather than interrupting) whatever else may be
    // playing and does not require the session to duck other audio — the
    // reader is not itself a sound source, it only needs the session active
    // enough for `outputVolume` to report real changes.
    try? AVAudioSession.sharedInstance().setCategory(.ambient)
    try? AVAudioSession.sharedInstance().setActive(true)

    // The volume view has to sit in a real window for its slider to
    // register `UIControlEvents`-driven volume changes; attaching it to the
    // key window each time observation starts, rather than once at launch,
    // is what keeps it working across a scene reconnect.
    if let window = UIApplication.shared.connectedScenes
      .compactMap({ ($0 as? UIWindowScene)?.keyWindow })
      .first
    {
      window.addSubview(volumeView)
    }

    lastKnownVolume = AVAudioSession.sharedInstance().outputVolume
    AVAudioSession.sharedInstance().addObserver(
      self, forKeyPath: Self.volumeKeyPath, options: [.new], context: nil)
    observing = true
  }

  private func stopObserving() {
    guard observing else { return }
    AVAudioSession.sharedInstance().removeObserver(self, forKeyPath: Self.volumeKeyPath)
    volumeView.removeFromSuperview()
    observing = false
  }

  override func observeValue(
    forKeyPath keyPath: String?,
    of object: Any?,
    change: [NSKeyValueChangeKey: Any]?,
    context: UnsafeMutableRawPointer?
  ) {
    guard keyPath == Self.volumeKeyPath, enabled,
      let newVolume = change?[.newKey] as? Float
    else { return }

    // Suppressing this class's own reset from being read as a second press:
    // snapping the slider back below fires this same observer again, with a
    // value equal to what was already recorded.
    if abs(newVolume - lastKnownVolume) < 0.0001 { return }

    let direction = newVolume > lastKnownVolume ? "up" : "down"
    channel?.invokeMethod("onVolumeKey", arguments: direction)

    // Reset first, then record — the reset's own KVO callback will see
    // `lastKnownVolume` already equal to the value it is setting, and the
    // guard above will discard it as itself.
    volumeSlider?.value = lastKnownVolume
  }

  deinit {
    stopObserving()
  }
}
