import SwiftUI
import Foundation
#if os(iOS)
import AlarmKit
import AVFoundation
import ActivityKit
#endif

@main struct OrinTickApp: App {
    var body: some Scene { WindowGroup { Countdown() } }
}

struct Countdown: View {
    let lime = Color(red: 0.79, green: 0.98, blue: 0.33)
    let panel = Color(red: 0.16, green: 0.17, blue: 0.19)
    @State private var presets = [30, 60, 90, 180, 300, 600]
    @State private var total = 90
    @State private var left = 90
    @State private var end: Date?
    @State private var paused = false
    @State private var editing = false
    @State private var original: Int?
    @State private var manage = false
    @State private var fromPreset = true
    @State private var minutes = 0
    @State private var seconds = 0

    func clock(_ t: Int) -> String {
        (t < 600 ? "0" : "") + String(t / 60) + ":" + (t % 60 < 10 ? "0" : "") + String(t % 60)
    }

    #if os(iOS)
    @State private var busy = false
    @State private var problem: String?
    @Environment(\.scenePhase) private var phase
    private let manager = AlarmManager.shared
    // Keep the previous identifier for timers started before this upgrade.
    @State private var timerID = UUID(uuidString: UserDefaults.standard.string(forKey: "timerID") ?? "")
        ?? UUID(uuidString: "B2AF0A81-D420-441F-8AE5-3EFA3C9C97FA")!

    private func persist() {
        let defaults = UserDefaults.standard
        defaults.set(timerID.uuidString, forKey: "timerID")
        defaults.set(!fromPreset, forKey: "temporary")
        defaults.set(paused, forKey: "paused")
        defaults.set(total, forKey: "duration")
        defaults.set(left, forKey: "remaining")
        defaults.set(end, forKey: "deadline")
    }

    private func restore() {
        guard !busy else { return }
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: "duration") > 0 else { return }
        fromPreset = !defaults.bool(forKey: "temporary")
        paused = defaults.bool(forKey: "paused")
        total = defaults.integer(forKey: "duration")
        left = defaults.integer(forKey: "remaining")
        end = defaults.object(forKey: "deadline") as? Date
        if let deadline = end {
            left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            if left == 0 {
                settings = false
                editing = false
                end = nil
                persist()
            }
        }
        reconcileAlarm()
    }

    private func reconcileAlarm() {
        // Read a fresh snapshot so a delayed cancellation cannot reset a replacement timer.
        guard !busy, end != nil || paused,
              let alarms = try? manager.alarms else { return }
        let current = alarms.first { $0.id == timerID }
        guard current == nil || current?.state == .alerting else { return }
        let finished = current?.state == .alerting || (end.map { $0 <= Date() } ?? false)
        left = finished ? 0 : total
        end = nil
        paused = false
        if finished {
            settings = false
            editing = false
            stopPreview()
        }
        persist()
    }

    private func cancelSignal() throws {
        try StopTimerIntent.stop(timerID)
    }

    @MainActor private func startSignal(replacement: Int? = nil, saved: Bool = false) async {
        defer { busy = false }
        do {
            guard try await manager.requestAuthorization() == .authorized else {
                problem = "Allow alarms for Orin Tick in iPhone Settings to start a timer."
                return
            }
            if replacement == nil, paused, let current = try manager.alarms.first(where: { $0.id == timerID }),
               current.state == .paused, left > 0 {
                try manager.resume(id: timerID)
                paused = false
                end = Date().addingTimeInterval(Double(left))
                persist()
                return
            }
            let duration = replacement ?? (left == 0 ? total : left)
            try cancelSignal()
            end = nil
            left = total
            paused = false
            persist()
            let alert: AlarmPresentation.Alert
            if #available(iOS 26.1, *) {
                alert = AlarmPresentation.Alert(title: "Time’s up")
            } else {
                let stop = AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill")
                alert = AlarmPresentation.Alert(title: "Time’s up", stopButton: stop)
            }
            let pause = AlarmButton(text: "Pause", textColor: .white, systemImageName: "pause.fill")
            let resume = AlarmButton(text: "Resume", textColor: .white, systemImageName: "play.fill")
            let presentation = AlarmPresentation(alert: alert,
                countdown: .init(title: "Timer", pauseButton: pause),
                paused: .init(title: "Pause", resumeButton: resume))
            let attributes = AlarmAttributes(presentation: presentation,
                                             metadata: TimerInfo(), tintColor: lime)
            let deadline = Date().addingTimeInterval(Double(duration))
            let config = AlarmManager.AlarmConfiguration<TimerInfo>.timer(
                duration: Double(duration), attributes: attributes, sound: .named(soundName))
            let newID = UUID()
            _ = try await manager.schedule(id: newID, configuration: config)
            timerID = newID
            if replacement != nil { fromPreset = saved }
            total = duration
            if fromPreset { used(duration) }
            editing = false
            paused = false
            left = duration
            end = deadline
            persist()
        } catch { problem = "Could not start the timer. " + error.localizedDescription }
    }
    #endif

    func storePresets() {
        #if os(iOS)
        UserDefaults.standard.set(presets, forKey: "times")
        #endif
    }

    func used(_ t: Int) {
        guard presets.contains(t) else { return }
        presets = [t] + presets.filter { $0 != t }
        storePresets()
    }

    func launch(_ t: Int, saved: Bool) {
        guard t > 0 else { return }
        #if os(iOS)
        guard !busy else { return }
        busy = true
        Task { await startSignal(replacement: t, saved: saved) }
        #else
        total = t
        left = t
        fromPreset = saved
        if saved { used(t) }
        end = Date().addingTimeInterval(Double(t))
        paused = false
        editing = false
        #endif
    }

    func edit(_ t: Int?) {
        original = t
        minutes = (t ?? 0) / 60
        seconds = (t ?? 0) % 60
        manage = false
        editing = true
    }

    func finishEdit(_ value: Int?) {
        if let old = original, let index = presets.firstIndex(of: old) {
            if let t = value { presets[index] = t }
            else { presets.remove(at: index) }
            if total == old && value != old {
                fromPreset = false
                #if os(iOS)
                persist()
                #endif
            }
        } else if let t = value { presets.append(t) }
        storePresets()
        editing = false
    }

    func preset(_ t: Int) -> some View {
        let active = fromPreset && total == t
        let label = Text(clock(t)).font(.system(size: 19, weight: .semibold))
            .foregroundColor(active ? .black : .white)
            .frame(maxWidth: .infinity).frame(height: 54)
            .background(active ? lime : panel).cornerRadius(18)
            .contentShape(Rectangle())
        #if os(iOS)
        return label.gesture(LongPressGesture(minimumDuration: 0.5).exclusively(before: TapGesture())
            .onEnded { event in
                switch event {
                case .first: edit(t)
                case .second: if manage { edit(t) } else { launch(t, saved: true) }
                }
            })
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if manage { edit(t) } else { launch(t, saved: true) } }
            .accessibilityAction(named: "Edit") { edit(t) }
        #else
        return label.onLongPressGesture { edit(t) }
            .onTapGesture { if !editing { if manage { edit(t) } else { launch(t, saved: true) } } }
        #endif
    }

    func select(_ t: Int) {
        #if os(iOS)
        guard !busy else { return }
        if manager.authorizationState == .authorized {
            do { try cancelSignal() }
            catch { problem = error.localizedDescription; return }
        }
        #endif
        end = nil
        paused = false
        total = t
        left = t
        #if os(iOS)
        persist()
        #endif
    }

    func toggle() {
        #if os(iOS)
        guard !busy else { return }
        if let deadline = end {
            do { try manager.pause(id: timerID) }
            catch { problem = error.localizedDescription; return }
            left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            end = nil
            paused = true
            persist()
        } else {
            busy = true
            Task { await startSignal() }
        }
        #else
        if end != nil { end = nil; paused = true }
        else {
            if !paused && fromPreset { used(total) }
            paused = false
            if left == 0 { left = total }
            end = Date().addingTimeInterval(Double(left))
        }
        #endif
    }

    func key(_ title: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 19, weight: .semibold))
                .foregroundColor(active ? .black : .white)
                .frame(maxWidth: .infinity).frame(height: 54)
                .background(active ? lime : panel).cornerRadius(18)
        }.buttonStyle(.plain)
    }

    func adjust(_ label: String, value: Binding<Int>, limit: Int) -> some View {
        VStack(spacing: 16) {
            Text(label).foregroundColor(.gray)
            key("+") { value.wrappedValue = (value.wrappedValue + 1) % limit }
            Text(String(value.wrappedValue)).font(.system(size: 50, weight: .medium))
            key("−") { value.wrappedValue = (value.wrappedValue + limit - 1) % limit }
        }
    }

    @State private var settings = false
    @State private var tone = 0
    @State private var level = 15
    private let tones = ["Double Beep", "Bell", "Droplets", "Three Notes"]
    private var soundName: String { "orin-\(tone)-\(level).wav" }

    #if os(iOS)
    @State private var player: AVAudioPlayer?

    @State private var previewEnd: Task<Void, Never>?

    private func stopPreview() {
        previewEnd?.cancel()
        previewEnd = nil
        guard let sample = player else { return }
        sample.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func listen() {
        if player != nil {
            stopPreview()
            return
        }
        guard let url = Bundle.main.url(forResource: soundName, withExtension: nil) else {
            problem = "Sound file missing."
            return
        }
        do {
            let sample = try AVAudioPlayer(contentsOf: url)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            player = sample
            guard session.outputVolume > 0 else {
                stopPreview()
                problem = "Turn up media volume to hear the preview."
                return
            }
            guard sample.prepareToPlay(), sample.play() else {
                stopPreview()
                problem = "Could not play the sound."
                return
            }
            previewEnd = Task { @MainActor in
                do { try await Task.sleep(for: .seconds(sample.duration)) }
                catch { return }
                if player === sample { stopPreview() }
            }
        } catch {
            stopPreview()
            problem = error.localizedDescription
        }
    }
    #endif

    private func updateSound(_ index: Int, _ volume: Int) {
        tone = index
        level = min(100, max(5, volume))
        #if os(iOS)
        stopPreview()
        UserDefaults.standard.set(index, forKey: "tone")
        UserDefaults.standard.set(level, forKey: "level")
        #endif
    }

    private var soundSettings: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Settings").font(.system(size: 30, weight: .bold))
                Spacer()
                Button(action: {
                    #if os(iOS)
                    stopPreview()
                    #endif
                    settings = false
                }) { Text("Done").foregroundColor(lime).frame(height: 44) }
            }
            Spacer()
            HStack { Text("Sound").font(.headline); Spacer() }
            ForEach(0..<tones.count, id: \.self) { i in
                key(tones[i], active: tone == i) { updateSound(i, level) }
            }
            Spacer()
            HStack {
                Text("Alarm Volume").font(.headline)
                Spacer()
                Text(String(level) + "%").font(.title2).foregroundColor(lime)
            }
            HStack {
                key("−") { updateSound(tone, level - 5) }
                key("+") { updateSound(tone, level + 5) }
            }
            Text("Applies to the next timer. Your iPhone volume stays the same.")
                .font(.system(size: 15)).foregroundColor(.gray)
            Spacer()
            #if os(iOS)
            key(player == nil ? "Preview Sound" : "Stop Preview", active: true) { listen() }
            Text("Preview uses media volume, even in Silent Mode. Alarm volume may differ.")
                .font(.footnote).foregroundColor(.gray)
            #else
            Text("Sound preview is available on iPhone").font(.system(size: 15)).foregroundColor(lime)
            #endif
        }
    }

    var body: some View {
        ZStack {
            Color(red: 0.065, green: 0.07, blue: 0.085).ignoresSafeArea()
            if settings {
                soundSettings.foregroundColor(.white).padding(22)
            } else {
            VStack(spacing: 18) {
                HStack {
                    Text(editing ? (original == nil ? "New Timer" : "Preset") : "Timer").font(.system(size: 32, weight: .bold))
                    Spacer()
                    if !editing {
                        Button(action: { settings = true }) {
                            #if os(iOS)
                            Image(systemName: "gearshape").font(.title2).foregroundColor(lime)
                                .frame(width: 46, height: 46).background(panel).clipShape(Circle())
                                .accessibilityLabel("Settings")
                            #else
                            Text("⚙").font(.system(size: 26)).foregroundColor(lime)
                                .frame(width: 46, height: 46).background(panel).clipShape(Circle())
                            #endif
                        }
                        Button(action: { edit(nil) }) {
                            Text("+").font(.system(size: 30)).foregroundColor(lime)
                                .frame(width: 46, height: 46).background(panel).clipShape(Circle())
                        }
                    }
                }
                Spacer()
                if editing {
                    HStack(spacing: 20) {
                        adjust("Minutes", value: $minutes, limit: 100)
                        adjust("Seconds", value: $seconds, limit: 60)
                    }
                    Spacer()
                    let t = minutes * 60 + seconds
                    let duplicate = presets.contains(t) && original != t
                    if original == nil {
                        key("Start Once", active: t > 0) { launch(t, saved: false) }
                    }
                    key(duplicate ? "Already Saved" : original == nil ? "Save as Preset" : "Save",
                        active: original != nil && t > 0 && !duplicate) {
                        if t > 0 && !duplicate { finishEdit(t) }
                    }
                    if original != nil {
                        if t > 0 && t != original && !duplicate {
                            key("Save as Copy") {
                                presets.append(t)
                                storePresets()
                                editing = false
                            }
                        }
                        Button(action: { finishEdit(nil) }) {
                            Text("Delete Preset").foregroundColor(.red).frame(height: 44)
                        }
                    }
                    key("Cancel") { editing = false }
                } else {
                    ZStack {
                        Circle().stroke(panel, lineWidth: 12)
                        Circle().trim(from: 0, to: CGFloat(left) / CGFloat(total))
                            .stroke(lime, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 8) {
                            Text(clock(left)).font(.system(size: 72, weight: .medium, design: .rounded)).monospacedDigit()
                            Text(left == 0 ? "Time’s up" : end != nil ? "Running" : paused ? "Paused" : "Minutes · Seconds")
                                .font(.system(size: 15)).foregroundColor(lime)
                        }
                    }.frame(width: 278, height: 278)
                    Spacer()
                    HStack(spacing: 12) {
                        key(left == 0 ? "Stop" : "Reset") { select(total) }
                        key(end != nil ? "Pause" : left == 0 ? "Repeat" : paused ? "Resume" : "Start", active: true) { toggle() }
                    }
                    HStack {
                        Text("Presets").font(.system(size: 21, weight: .bold))
                        Spacer()
                        Button(action: { manage.toggle() }) {
                            Text(manage ? "Done" : "Edit").foregroundColor(lime)
                        }
                    }
                    ScrollView {
                        VStack(spacing: 10) {
                            if presets.isEmpty { Text("Tap + to add a preset").foregroundColor(.gray) }
                            ForEach(0..<((presets.count + 2) / 3), id: \.self) { row in
                                HStack(spacing: 10) {
                                    ForEach(0..<3, id: \.self) { col in
                                        let i = row * 3 + col
                                        if i < presets.count {
                                            let t = presets[i]
                                            preset(t)
                                        } else { Color.clear.frame(maxWidth: .infinity) }
                                    }
                                }
                            }
                        }
                    }.frame(height: 120)
                }
            }.foregroundColor(.white).padding(22)
            }
        }
        #if os(iOS)
        .disabled(busy)
        .task {
            for await _ in manager.alarmUpdates {
                guard !Task.isCancelled else { break }
                reconcileAlarm()
            }
        }
        .onChange(of: phase) { _, value in
            if value == .active { restore() } else { stopPreview() }
        }
        .alert("Timer", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("Close") { problem = nil }
        } message: { Text(problem ?? "") }
        #endif
        .onAppear {
            #if os(iOS)
            let index = UserDefaults.standard.integer(forKey: "tone")
            let volume = UserDefaults.standard.integer(forKey: "level")
            tone = tones.indices.contains(index) ? index : 0
            level = (5...100).contains(volume) && volume % 5 == 0 ? volume : 15
            if let saved = UserDefaults.standard.array(forKey: "times") as? [Int] { presets = saved }
            restore()
            #endif
        }
        .task(id: end) {
            while !Task.isCancelled && end != nil {
                if let deadline = end {
                    left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
                    if left == 0 {
                        settings = false
                        editing = false
                        #if os(iOS)
                        stopPreview()
                        #endif
                        end = nil
                        #if os(iOS)
                        persist()
                        #endif
                    }
                }
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
    }
}
