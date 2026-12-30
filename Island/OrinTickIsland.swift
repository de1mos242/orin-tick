import ActivityKit
import AlarmKit
import Foundation
import SwiftUI
import WidgetKit

private let accent = Color(red: 0.79, green: 0.98, blue: 0.33)

private struct Remaining: View {
    let state: AlarmPresentationState
    var body: some View {
        Group {
            switch state.mode {
            case .countdown(let timer):
                Text(timerInterval: min(timer.startDate, timer.fireDate)...timer.fireDate,
                     countsDown: true, showsHours: timer.totalCountdownDuration >= 3600)
            case .paused(let pause):
                let seconds = max(0, Int(ceil(pause.totalCountdownDuration - pause.previouslyElapsedDuration)))
                Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
            case .alert:
                Text("0:00")
            @unknown default:
                Text("—")
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .foregroundStyle(accent)
    }
}

private struct Status: View {
    let state: AlarmPresentationState
    var body: some View {
        switch state.mode {
        case .paused: Label("Paused", systemImage: "pause.fill")
        case .alert: Label("Time’s up", systemImage: "bell.fill")
        default: Label("Timer", systemImage: "timer")
        }
    }
}

@main
struct OrinTickIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<TimerInfo>.self) { context in
            HStack {
                Status(state: context.state).font(.headline).foregroundStyle(.white)
                Spacer()
                Remaining(state: context.state)
                    .font(.system(size: 36, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 166)
            }
            .padding(20)
            .activityBackgroundTint(Color(white: 0.09))
            .activitySystemActionForegroundColor(accent)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Status(state: context.state).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Remaining(state: context.state)
                        .font(.system(size: 42, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                }
            } compactLeading: {
                Status(state: context.state).labelStyle(.iconOnly).foregroundStyle(accent)
            } compactTrailing: {
                Remaining(state: context.state).font(.caption.bold()).frame(width: 50)
            } minimal: {
                Remaining(state: context.state).font(.system(size: 10, weight: .bold)).frame(width: 32)
            }
            .keylineTint(accent)
        }
    }
}
