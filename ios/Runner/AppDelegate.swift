import Flutter
import CoreMotion
import MediaPlayer
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let network = NWPathMonitor()
  private let shakes = ShakeStream()
  private let liveActivity = LiveActivityBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    network.start(queue: DispatchQueue.global(qos: .utility))
    FlutterEventChannel(
      name: "melodysky/shake",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setStreamHandler(shakes)
    FlutterMethodChannel(
      name: "melodysky/library",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler(handleLibraryCall)
    FlutterMethodChannel(
      name: "melodysky/live",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler(liveActivity.handle)
  }

  private func handleLibraryCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestPermission":
      MPMediaLibrary.requestAuthorization { status in
        DispatchQueue.main.async { result(status == .authorized) }
      }
    case "songs":
      DispatchQueue.global(qos: .userInitiated).async {
        // Cloud-only and DRM-protected songs cannot be played by AVPlayer.
        let songs: [[String: Any]] = (MPMediaQuery.songs().items ?? []).compactMap { item in
          guard !item.isCloudItem, !item.hasProtectedAsset, let url = item.assetURL else {
            return nil
          }
          var song: [String: Any] = [
            "id": String(item.persistentID),
            "durationMs": Int(item.playbackDuration * 1000),
            "uri": url.absoluteString,
          ]
          song["title"] = item.title
          song["artist"] = item.artist
          song["album"] = item.albumTitle
          song["addedSeconds"] = Int(item.dateAdded.timeIntervalSince1970)
          return song
        }
        DispatchQueue.main.async { result(songs) }
      }
    case "isLowRam":
      // Under 3 GB of memory.
      result(ProcessInfo.processInfo.physicalMemory < 3_000_000_000)
    case "isOnWifi":
      result(network.currentPath.usesInterfaceType(.wifi))
    case "lyrics":
      guard let text = call.arguments as? String, let id = UInt64(text) else {
        return result(nil)
      }
      let query = MPMediaQuery.songs()
      query.addFilterPredicate(
        MPMediaPropertyPredicate(value: id, forProperty: MPMediaItemPropertyPersistentID))
      result(query.items?.first?.lyrics)
    case "artwork":
      guard let text = call.arguments as? String, let id = UInt64(text) else {
        return result(nil)
      }
      let query = MPMediaQuery.songs()
      query.addFilterPredicate(
        MPMediaPropertyPredicate(value: id, forProperty: MPMediaItemPropertyPersistentID))
      let image = query.items?.first?.artwork?.image(at: CGSize(width: 512, height: 512))
      result(image?.pngData().map(FlutterStandardTypedData.init(bytes:)))
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// Sends an event for each hard shake, at most one every two seconds.
private final class ShakeStream: NSObject, FlutterStreamHandler {
  private let motion = CMMotionManager()
  private var last = Date.distantPast

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    motion.accelerometerUpdateInterval = 0.1
    motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
      guard let self, let a = data?.acceleration,
        (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot() > 2.7,
        Date().timeIntervalSince(self.last) > 2
      else { return }
      self.last = Date()
      events(nil)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    motion.stopAccelerometerUpdates()
    return nil
  }
}
