import Foundation

enum TimerSync: Equatable {
    case reset
    case alerting
    case paused(TimeInterval)
    case countdown(Date)
    case unchanged

    enum Snapshot {
        case alerting
        case paused(TimeInterval?)
        case countdown(Date?)
        case scheduled
    }

    static func resolve(id: UUID, alarms: [UUID: Snapshot], deadline: Date?,
                        pausedRemaining: TimeInterval?, now: Date) -> TimerSync {
        switch alarms[id] {
        case nil:
            return .reset
        case .alerting:
            return .alerting
        case .paused(let remaining):
            // ActivityKit can lag behind the alarm update.
            guard let seconds = remaining ?? deadline?.timeIntervalSince(now),
                  seconds > 0 else { return .unchanged }
            return .paused(seconds)
        case .countdown(let fireDate):
            if let date = fireDate, date > now { return .countdown(date) }
            if let seconds = pausedRemaining, seconds > 0 {
                return .countdown(now.addingTimeInterval(seconds))
            }
            return .unchanged
        case .scheduled:
            return .unchanged
        }
    }
}
