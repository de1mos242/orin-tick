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

private func rgb(_ value: Int) -> Color {
    Color(red: Double(value >> 16) / 255,
          green: Double((value >> 8) & 255) / 255,
          blue: Double(value & 255) / 255)
}

private struct Palette {
    let name: String
    let sky, middle, glow, base, highlight: Int
    var light = false
    var ink: Color { light ? rgb(0x101c38) : .white }
    var accent: Color { rgb(highlight) }
    var selectedInk: Color { light ? .white : rgb(0x101425) }
    var activityColor: Int { light ? glow : highlight }
    var backdrop: LinearGradient {
        LinearGradient(gradient: Gradient(stops: [
            .init(color: rgb(sky), location: 0.1),
            .init(color: rgb(middle), location: 0.42),
            .init(color: rgb(glow), location: 0.59),
            .init(color: rgb(middle), location: 0.74),
            .init(color: rgb(base), location: 0.98)
        ]), startPoint: UnitPoint(x: 0.1, y: 0.02), endPoint: UnitPoint(x: 0.9, y: 0.98))
    }

    static let all = [
        Palette(name: "Dusk", sky: 0x0D1038, middle: 0x493389, glow: 0xEE8C9F, base: 0x1C123F, highlight: 0xEAC6FF),
        Palette(name: "Lagoon", sky: 0x021F30, middle: 0x005965, glow: 0x2FD5BA, base: 0x03232D, highlight: 0x7CFFE6),
        Palette(name: "Apricot", sky: 0xFFF7EF, middle: 0xFFE2CF, glow: 0xFFA687, base: 0xFFF2E6, highlight: 0xBA4205, light: true),
        Palette(name: "Moss", sky: 0x0D1915, middle: 0x244431, glow: 0x92AE43, base: 0x112217, highlight: 0xCDFF58),
        Palette(name: "Glacier", sky: 0xF5F9FF, middle: 0xCEDFFF, glow: 0x8ABFFF, base: 0xDAEAFF, highlight: 0x124ED5, light: true),
        Palette(name: "Darcula", sky: 0x202124, middle: 0x31343A, glow: 0x546F8A, base: 0x2B2B2B, highlight: 0xFFAA64),
        Palette(name: "Monokai", sky: 0x22241F, middle: 0x39362E, glow: 0xB72861, base: 0x21221D, highlight: 0xA6E22E),
        Palette(name: "IntelliJ Light", sky: 0xFFFFFF, middle: 0xEFF0F3, glow: 0xACC8FF, base: 0xF7F8FA, highlight: 0x254EBA, light: true),
        Palette(name: "Nord", sky: 0x242C3B, middle: 0x3B4A61, glow: 0x648C9C, base: 0x2E3440, highlight: 0x8FDFED),
        Palette(name: "Solarized", sky: 0x002B36, middle: 0x073642, glow: 0x267F80, base: 0x00212D, highlight: 0xFFD05D)
    ]
}

private extension View {
    func glassSurface(_ theme: Palette, radius: CGFloat, selected: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let tint = selected ? theme.accent : (theme.light ? Color.white.opacity(0.39) : Color.black.opacity(0.2))
        #if os(iOS)
        return self.background(selected ? theme.accent : Color.clear, in: shape)
            .glassEffect(.regular.tint(tint), in: shape)
        #else
        return self.background(tint).background(Color.white.opacity(0.12)).clipShape(shape)
            .overlay(shape.stroke(Color.white.opacity(0.45), lineWidth: 1))
        #endif
    }
}

private struct TimerDial: View {
    let theme: Palette
    let size: CGFloat
    let deadline: Date?
    let duration: Int
    let remaining: TimeInterval
    let digits: String
    let status: String

    private func arc(seconds: TimeInterval) -> some View {
        let fraction = min(1, max(0, seconds / Double(duration)))
        return Circle().trim(from: 0, to: CGFloat(fraction))
            .stroke(theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            .rotationEffect(.degrees(-90)).padding(10)
            .shadow(color: theme.accent.opacity(0.6), radius: 5)
    }

    var body: some View {
        ZStack {
            Circle().fill(theme.light ? Color.white.opacity(0.28) : Color.black.opacity(0.24))
                .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5))
            Circle().stroke(theme.ink.opacity(0.13), lineWidth: 7).padding(10)
            if let deadline {
                TimelineView(.animation) { frame in
                    arc(seconds: deadline.timeIntervalSince(frame.date))
                }
            } else {
                arc(seconds: remaining)
            }
            Path { path in
                let center = size / 2
                for index in 0..<60 {
                    let angle = Double(index) * Double.pi / 30
                    let r = center - 21
                    let inner = r - (index % 5 == 0 ? 9 : 4)
                    path.move(to: CGPoint(x: center + r * cos(angle), y: center + r * sin(angle)))
                    path.addLine(to: CGPoint(x: center + inner * cos(angle), y: center + inner * sin(angle)))
                }
            }.stroke(theme.ink.opacity(0.8), lineWidth: 1.4)
                .allowsHitTesting(false).accessibilityHidden(true)
            Text(digits).font(.system(size: size * 0.238, weight: .medium, design: .rounded))
                .monospacedDigit()
            if !status.isEmpty {
                Text(status).font(.system(size: 14, weight: .medium)).offset(y: size * 0.17)
            }
        }.frame(width: size, height: size)
    }
}

struct Countdown: View {
    @State private var themeName = "Dusk"
    @State private var choosing = false
    private var theme: Palette { Palette.all.first { $0.name == themeName } ?? Palette.all[0] }
    @State private var presets = [30, 60, 90, 180, 300, 600]
    @State private var total = 90
    @State private var left = 90
    private var isFinished: Bool { left == 0 }
    @State private var end: Date?
    @State private var paused = false
    @State private var pausedSeconds: TimeInterval = 0
    private var remaining: TimeInterval { paused ? pausedSeconds : Double(left) }

    private func freeze(at deadline: Date) {
        pausedSeconds = min(Double(total), max(0, deadline.timeIntervalSinceNow))
        left = Int(pausedSeconds.rounded(.up))
        end = nil
        paused = pausedSeconds > 0
    }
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
        defaults.set(remaining, forKey: "remaining")
        defaults.set(end, forKey: "deadline")
    }

    private func restore() {
        guard !busy else { return }
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: "duration") > 0 else { return }
        fromPreset = !defaults.bool(forKey: "temporary")
        paused = defaults.bool(forKey: "paused")
        total = defaults.integer(forKey: "duration")
        pausedSeconds = defaults.double(forKey: "remaining")
        left = Int(pausedSeconds.rounded(.up))
        end = defaults.object(forKey: "deadline") as? Date
        if let deadline = end {
            left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            if isFinished {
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
        guard !busy, end != nil || paused || isFinished,
              let alarms = try? manager.alarms else { return }
        let activity = Activity<AlarmAttributes<TimerInfo>>.activities
            .first { $0.content.state.alarmID == timerID }?.content.state
        var snapshots: [UUID: TimerSync.Snapshot] = [:]
        for alarm in alarms where alarm.id == timerID {
            switch alarm.state {
            case .alerting:
                snapshots[alarm.id] = .alerting
            case .paused:
                if case .paused(let pause) = activity?.mode {
                    snapshots[alarm.id] = .paused(pause.totalCountdownDuration - pause.previouslyElapsedDuration)
                } else {
                    snapshots[alarm.id] = .paused(nil)
                }
            case .countdown:
                if case .countdown(let timer) = activity?.mode {
                    snapshots[alarm.id] = .countdown(timer.fireDate)
                } else {
                    snapshots[alarm.id] = .countdown(nil)
                }
            default:
                snapshots[alarm.id] = .scheduled
            }
        }
        let now = Date()
        switch TimerSync.resolve(id: timerID, alarms: snapshots, deadline: end,
                                 pausedRemaining: paused ? pausedSeconds : nil, now: now) {
        case .unchanged:
            return
        case .reset:
            end = nil
            paused = false
            left = total
        case .alerting:
            if isFinished && end == nil && !paused { return }
            end = nil
            paused = false
            left = 0
            settings = false
            editing = false
            stopPreview()
        case .paused(let seconds):
            end = nil
            paused = true
            pausedSeconds = min(Double(total), seconds)
            left = Int(pausedSeconds.rounded(.up))
        case .countdown(let deadline):
            end = deadline
            paused = false
            left = Int(deadline.timeIntervalSince(now).rounded(.up))
        }
        persist()
    }

    private func cancelSignal() throws {
        try StopTimerIntent.stop(timerID)
    }

    @MainActor private func startSignal(replacement: Int? = nil, saved: Bool = false) async {
        defer {
            busy = false
            reconcileAlarm()
        }
        do {
            guard try await manager.requestAuthorization() == .authorized else {
                problem = "Allow alarms for Orin Tick in iPhone Settings to start a timer."
                return
            }
            if replacement == nil, paused, let current = try manager.alarms.first(where: { $0.id == timerID }),
               current.state == .paused, left > 0 {
                try manager.resume(id: timerID)
                end = Date().addingTimeInterval(remaining)
                paused = false
                persist()
                return
            }
            let duration = replacement ?? (isFinished ? total : left)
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
                                             metadata: TimerInfo(accentRGB: theme.activityColor), tintColor: rgb(theme.activityColor))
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
            .foregroundColor(active ? theme.selectedInk : theme.ink)
            .frame(maxWidth: .infinity).frame(height: 54)
            .glassSurface(theme, radius: 27, selected: active)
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
            freeze(at: deadline)
            persist()
        } else {
            busy = true
            Task { await startSignal() }
        }
        #else
        if let deadline = end { freeze(at: deadline) }
        else {
            if !paused && fromPreset { used(total) }
            if isFinished { left = total }
            end = Date().addingTimeInterval(remaining)
            paused = false
        }
        #endif
    }

    func key(_ title: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 19, weight: .semibold))
                .foregroundColor(active ? theme.selectedInk : theme.ink)
                .frame(maxWidth: .infinity).frame(height: 54)
                .glassSurface(theme, radius: 27, selected: active)
        }.buttonStyle(.plain)
    }

    func adjust(_ label: String, value: Binding<Int>, limit: Int) -> some View {
        VStack(spacing: 16) {
            Text(label).foregroundColor(theme.ink.opacity(0.82))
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

    private func themeButton(_ item: Palette) -> some View {
        Button(action: {
            themeName = item.name
            #if os(iOS)
            UserDefaults.standard.set(item.name, forKey: "appearance")
            #endif
        }) {
            HStack(spacing: 8) {
                Circle().trim(from: 0.1, to: 0.95)
                    .stroke(item.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 23, height: 23)
                Text(item.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if themeName == item.name { Text("✓").font(.headline) }
            }
            .foregroundColor(item.ink).padding(.horizontal, 12).frame(height: 76)
            .background((item.light ? Color.white : Color.black).opacity(0.22))
            .background(item.backdrop)
            .clipShape(RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(
                themeName == item.name ? theme.ink : Color.white.opacity(0.35),
                lineWidth: themeName == item.name ? 3 : 1))
        }.buttonStyle(.plain)
    }

    private var gallery: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Appearance").font(.system(size: 29, weight: .bold))
                Spacer()
                Button(action: { choosing = false }) { Text("Done").frame(height: 44) }
            }
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(0..<(Palette.all.count / 2), id: \.self) { row in
                        HStack(spacing: 12) {
                            themeButton(Palette.all[row * 2])
                            themeButton(Palette.all[row * 2 + 1])
                        }
                    }
                }.padding(3)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 14) {
            Button(action: { if isFinished { toggle() } else { select(total) } }) {
                #if os(iOS)
                Image(systemName: isFinished ? "repeat" : "arrow.counterclockwise")
                    .font(.title2).frame(width: 62, height: 62)
                #else
                Text(isFinished ? "⟳" : "↺").font(.title).frame(width: 62, height: 62)
                #endif
            }.buttonStyle(.plain).glassSurface(theme, radius: 31)
                .accessibilityLabel(isFinished ? "Repeat" : "Reset")
            Button(action: { if isFinished { select(total) } else { toggle() } }) {
                HStack(spacing: 10) {
                    #if os(iOS)
                    Image(systemName: isFinished ? "stop.fill" : end == nil ? "play.fill" : "pause.fill")
                    #else
                    Text(isFinished ? "■" : end == nil ? "▶" : "Ⅱ")
                    #endif
                    Text(end != nil ? "Pause" : isFinished ? "Stop" : paused ? "Resume" : "Start")
                }
                .font(.system(size: 23, weight: .semibold))
                .foregroundColor(theme.light || isFinished ? theme.selectedInk : theme.ink)
                .frame(maxWidth: .infinity).frame(height: 62)
                .contentShape(Capsule())
            }.buttonStyle(.plain).glassSurface(theme, radius: 31, selected: theme.light || isFinished)
        }
    }

    private var soundSettings: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Settings").font(.system(size: 30, weight: .bold))
                Spacer()
                Button(action: {
                    #if os(iOS)
                    stopPreview()
                    #endif
                    settings = false
                }) { Text("Done").foregroundColor(theme.ink).frame(height: 44) }
            }
            Button(action: {
                #if os(iOS)
                stopPreview()
                #endif
                choosing = true
            }) {
                HStack {
                    Text("Appearance").font(.headline)
                    Spacer()
                    Text(theme.name + "  ›")
                }.padding(.horizontal, 18).frame(height: 54).glassSurface(theme, radius: 27)
            }.buttonStyle(.plain)
            HStack { Text("Sound").font(.headline); Spacer() }
            ForEach(0..<tones.count, id: \.self) { i in
                key(tones[i], active: tone == i) { updateSound(i, level) }
            }
            Spacer()
            HStack {
                Text("Alarm Volume").font(.headline)
                Spacer()
                Text(String(level) + "%").font(.title2).foregroundColor(theme.ink)
            }
            HStack {
                key("−") { updateSound(tone, level - 5) }
                key("+") { updateSound(tone, level + 5) }
            }
            Text("Applies to the next timer. Your iPhone volume stays the same.")
                .font(.system(size: 15)).foregroundColor(theme.ink.opacity(0.82))
            Spacer()
            #if os(iOS)
            key(player == nil ? "Preview Sound" : "Stop Preview", active: true) { listen() }
            Text("Preview uses media volume, even in Silent Mode. Alarm volume may differ.")
                .font(.footnote).foregroundColor(theme.ink.opacity(0.82))
            #else
            Text("Sound preview is available on iPhone").font(.system(size: 15)).foregroundColor(theme.ink)
            #endif
        }
    }

    private func screen(_ dialSize: CGFloat) -> some View {
        Group {
            if settings {
                if choosing { gallery }
                else { ScrollView { soundSettings } }
            } else {
                VStack(spacing: 12) {
                    HStack {
                        Text(editing ? (original == nil ? "New Timer" : "Preset") : "Timer").font(.system(size: 32, weight: .bold))
                        Spacer()
                        if !editing {
                            Button(action: { choosing = false; settings = true }) {
                                #if os(iOS)
                                Image(systemName: "gearshape").font(.title2).foregroundColor(theme.ink)
                                    .frame(width: 46, height: 46).glassSurface(theme, radius: 23)
                                    .accessibilityLabel("Settings")
                                #else
                                Text("⚙").font(.system(size: 26)).foregroundColor(theme.ink)
                                    .frame(width: 46, height: 46).glassSurface(theme, radius: 23)
                                #endif
                            }
                            Button(action: { edit(nil) }) {
                                Text("+").font(.system(size: 30)).foregroundColor(theme.ink)
                                    .frame(width: 46, height: 46).glassSurface(theme, radius: 23)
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
                                Text("Delete Preset").foregroundColor(theme.light ? rgb(0x9C1732) : rgb(0xFFB5B8)).frame(height: 44)
                            }
                        }
                        key("Cancel") { editing = false }
                    } else {
                        if isFinished {
                            Button(action: { select(total) }) {
                                TimerDial(theme: theme, size: dialSize, deadline: nil,
                                          duration: total, remaining: 0, digits: clock(0),
                                          status: "Tap to stop")
                                    .contentShape(Circle())
                            }.buttonStyle(.plain).accessibilityLabel("Time’s up. Stop timer")
                        } else {
                            TimerDial(theme: theme, size: dialSize,
                                      deadline: end, duration: total, remaining: remaining,
                                      digits: clock(left), status: paused ? "Paused" : "")
                        }
                        Spacer()
                        VStack(spacing: 10) {
                            HStack {
                                Text("Presets").font(.system(size: 21, weight: .bold))
                                Spacer()
                                Button(action: { manage.toggle() }) {
                                    Text(manage ? "Done" : "Edit").foregroundColor(theme.ink)
                                }
                            }
                            ScrollView {
                                VStack(spacing: 10) {
                                    if presets.isEmpty { Text("Tap + to add a preset").foregroundColor(theme.ink.opacity(0.82)) }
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
                        }.padding(16).glassSurface(theme, radius: 32)
                        controls
                    }
                }
            }
        }.foregroundColor(theme.ink).padding(20)
    }

    var body: some View {
        ZStack {
            theme.backdrop.ignoresSafeArea()
            if settings || editing {
                (theme.light ? Color.white : Color.black).opacity(0.35).ignoresSafeArea()
            }
            GeometryReader { geo in
                let diameter = min(320, min(geo.size.width - 66, max(152, geo.size.height - 435)))
                if geo.size.height < 590 && !settings {
                    ScrollView { screen(diameter) }
                } else {
                    screen(diameter).frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
        #if os(iOS)
        .preferredColorScheme(theme.light ? .light : .dark)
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
            themeName = UserDefaults.standard.string(forKey: "appearance") ?? "Dusk"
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
                    if isFinished {
                        settings = false
                        editing = false
                        #if os(iOS)
                        stopPreview()
                        #endif
                        end = nil
                        #if os(iOS)
                        persist()
                        reconcileAlarm()
                        #endif
                    }
                }
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
    }
}
