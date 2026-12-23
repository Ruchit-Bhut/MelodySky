import ActivityKit
import Foundation

/// What the Live Activity (lock screen and Dynamic Island) shows. The app and
/// the widget extension both compile this file.
struct MusicActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var title: String
    var artist: String
    var playing: Bool
    /// When the song started or would have, so the system draws the moving
    /// progress without the app updating it every second.
    var start: Date
    var end: Date
    /// Where a paused song is, in seconds.
    var position: Double
    var duration: Double
  }
}
