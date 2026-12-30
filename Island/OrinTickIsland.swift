import ActivityKit
import AppIntents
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

private struct StopControl: View {
    let state: AlarmPresentationState

    var body: some View {
        Button(intent: StopTimerIntent(id: state.alarmID)) {
            Label("Stop", systemImage: "stop.fill")
                .font(.subheadline.bold())
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.black)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop timer")
    }
}

@main
struct OrinTickIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<TimerInfo>.self) { context in
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Status(state: context.state).font(.subheadline).foregroundStyle(.white)
                    Remaining(state: context.state)
                        .font(.system(size: 34, weight: .medium, design: .rounded))
                }
                Spacer(minLength: 8)
                StopControl(state: context.state).fixedSize()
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
                    HStack {
                        Remaining(state: context.state)
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                        StopControl(state: context.state).fixedSize()
                    }
                    .padding(.horizontal, 8)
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
