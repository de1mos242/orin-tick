import Foundation

@main
struct TimerSyncTests {
    static func main() {
        let now = Date(timeIntervalSince1970: 100)
        let past = now.addingTimeInterval(-2)
        let future = now.addingTimeInterval(10)
        let id = UUID()
        let old = UUID()

        func resolve(_ alarms: [UUID: TimerSync.Snapshot], deadline: Date? = nil,
                     paused: TimeInterval? = nil) -> TimerSync {
            TimerSync.resolve(id: id, alarms: alarms, deadline: deadline,
                              pausedRemaining: paused, now: now)
        }

        precondition(resolve([id: .alerting]) == .alerting)
        precondition(resolve([:], deadline: past) == .reset)
        precondition(resolve([:]) == .reset)
        var alarms: [UUID: TimerSync.Snapshot] = [old: .alerting, id: .countdown(future)]
        alarms.removeValue(forKey: old)
        precondition(resolve(alarms, deadline: future) == .countdown(future))
        precondition(resolve([id: .paused(12.5)], deadline: past) == .paused(12.5))
        precondition(resolve([id: .paused(nil)], deadline: future) == .paused(10))
        precondition(resolve([id: .countdown(future)], paused: 15) == .countdown(future))
        precondition(resolve([id: .countdown(nil)], paused: 10) == .countdown(future))
        print("PASS timer synchronization")
    }
}
