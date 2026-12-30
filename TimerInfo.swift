import AlarmKit
import AppIntents
import Foundation

struct TimerInfo: AlarmMetadata {
    // Older activities have no palette metadata.
    let accentRGB: Int?
}

struct StopTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop Timer"
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Timer ID") var timerID: String

    init() {}

    init(id: UUID) {
        timerID = id.uuidString
    }

    @MainActor
    static func stop(_ id: UUID) throws {
        let manager = AlarmManager.shared
        guard let alarm = try manager.alarms.first(where: { $0.id == id }) else { return }
        if alarm.state == .alerting {
            try manager.stop(id: id)
        } else {
            try manager.cancel(id: id)
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: timerID) {
            try Self.stop(id)
        }
        return .result()
    }
}
