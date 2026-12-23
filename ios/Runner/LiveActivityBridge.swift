import ActivityKit
import Flutter
import UIKit

/// Starts, updates and ends the song's Live Activity (lock screen and Dynamic
/// Island) for the Dart side.
final class LiveActivityBridge {
  private var activity: Any?

  init() {
    // The lock screen already shows the system's Now Playing, so a second card
    // from the Live Activity would be a second player. It is ended at the lock
    // and started again when the app is opened (iOS only starts one from the front).
    NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataWillBecomeUnavailableNotification,
      object: nil, queue: .main
    ) { [weak self] _ in
      guard #available(iOS 16.2, *) else { return }
      Task { await self?.end() }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *) else { return result(false) }
    switch call.method {
    case "update":
      guard let a = call.arguments as? [String: Any], let state = state(from: a) else {
        return result(false)
      }
      Task { result(await update(state)) }
    case "end":
      Task {
        await end()
        result(true)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.2, *)
  private func state(from a: [String: Any]) -> MusicActivityAttributes.ContentState? {
    guard let title = a["title"] as? String, let artist = a["artist"] as? String,
      let playing = a["playing"] as? Bool, let positionMs = a["positionMs"] as? Int,
      let durationMs = a["durationMs"] as? Int
    else { return nil }
    let position = Double(positionMs) / 1000
    let duration = Double(max(durationMs, 1)) / 1000
    let start = Date().addingTimeInterval(-position)
    return .init(
      title: title, artist: artist, playing: playing, start: start,
      end: start.addingTimeInterval(duration), position: position, duration: duration)
  }

  @available(iOS 16.2, *)
  private func update(_ state: MusicActivityAttributes.ContentState) async -> Bool {
    let content = ActivityContent(state: state, staleDate: nil)
    if let current = activity as? Activity<MusicActivityAttributes> {
      await current.update(content)
      return true
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
    do {
      activity = try Activity.request(
        attributes: MusicActivityAttributes(), content: content, pushType: nil)
      return true
    } catch {
      return false
    }
  }

  @available(iOS 16.2, *)
  private func end() async {
    // Also clears one left behind if the app was killed while playing.
    for a in Activity<MusicActivityAttributes>.activities {
      await a.end(nil, dismissalPolicy: .immediate)
    }
    activity = nil
  }
}
