import ActivityKit
import SwiftUI
import WidgetKit

private let accent = Color(red: 0.88, green: 0.36, blue: 0.17)

/// Moving while playing, still while paused.
private struct Progress: View {
  let state: MusicActivityAttributes.ContentState

  var body: some View {
    if state.playing {
      ProgressView(timerInterval: state.start...state.end, countsDown: false) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .tint(accent)
    } else {
      ProgressView(value: min(state.position, state.duration), total: max(state.duration, 1))
        .tint(accent)
    }
  }
}

private struct Bars: View {
  let playing: Bool

  var body: some View {
    Image(systemName: playing ? "play.fill" : "pause.fill")
      .foregroundStyle(accent)
  }
}

struct MusicLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MusicActivityAttributes.self) { context in
      // Lock screen and notification banner.
      let state = context.state
      HStack(spacing: 12) {
        Image(systemName: "music.note")
          .font(.title2)
          .foregroundStyle(accent)
          .frame(width: 44, height: 44)
          .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading, spacing: 6) {
          Text(state.title).font(.headline).lineLimit(1)
          Text(state.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
          Progress(state: state)
        }
        Bars(playing: state.playing)
      }
      .padding(16)
    } dynamicIsland: { context in
      let state = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "music.note").font(.title2).foregroundStyle(accent)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Bars(playing: state.playing).font(.title3)
        }
        DynamicIslandExpandedRegion(.center) {
          VStack(spacing: 2) {
            Text(state.title).font(.headline).lineLimit(1)
            Text(state.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          Progress(state: state).padding(.top, 4)
        }
      } compactLeading: {
        Image(systemName: "music.note").foregroundStyle(accent)
      } compactTrailing: {
        Bars(playing: state.playing)
      } minimal: {
        Bars(playing: state.playing)
      }
      .keylineTint(accent)
    }
  }
}
