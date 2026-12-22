import SwiftUI
import SwiftData

/// Mornings derived from stored challenge results.
struct MorningStats {
    let results: [ChallengeResult]
    var now = Date()
    private let calendar = Calendar.current

    private var successes: [Date] { results.filter(\.success).map(\.date) }

    var streak: Int { Streak.current(successes: successes, now: now) }
    var best: Int { Streak.best(successes: successes) }

    func won(_ date: Date) -> Bool {
        successes.contains { calendar.isDate($0, inSameDayAs: date) }
    }

    var thisMonth: [ChallengeResult] {
        results.filter { $0.success && calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
    }

    var lastDuration: Double? { results.filter(\.success).max { $0.date < $1.date }?.durationSeconds }

    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return total < 60 ? "\(total)s" : "\(total / 60)m \(total % 60)s"
    }
}

/// This month, Monday first, with a filled circle for each morning won.
struct MonthCard: View {
    let stats: MorningStats
    private let calendar = Calendar.current

    var body: some View {
        let first = calendar.dateInterval(of: .month, for: stats.now)?.start ?? stats.now
        let count = calendar.range(of: .day, in: .month, for: stats.now)?.count ?? 30
        // Weekday is 1 for Sunday.
        let lead = (calendar.component(.weekday, from: first) + 5) % 7
        let rows = (lead + count + 6) / 7
        VStack(spacing: 10) {
            HStack {
                Text(stats.now.formatted(.dateTime.month(.wide))).type(.option)
                Spacer()
                Text("\(stats.streak) day streak").type(.caption, OL.green)
            }
            week { column in
                Text(["M", "T", "W", "T", "F", "S", "S"][column]).type(.small, OL.muted)
            }
            ForEach(0..<rows, id: \.self) { row in
                week { column in
                    let day = row * 7 + column - lead + 1
                    if day >= 1, day <= count, let date = calendar.date(byAdding: .day, value: day - 1, to: first) {
                        cell(day, date)
                    }
                }
            }
        }
        .padding(18)
        .card()
    }

    private func week(@ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<7) { column in
                if column > 0 { Spacer(minLength: 0) }
                ZStack { cell(column) }.frame(width: 34, height: 34)
            }
        }
    }

    private func cell(_ day: Int, _ date: Date) -> some View {
        let today = calendar.isDate(date, inSameDayAs: stats.now)
        let won = stats.won(date)
        let past = date < stats.now && !today
        return Text("\(day)")
            .type(.caption, today || won ? .white : OL.muted)
            .frame(width: 34, height: 34)
            .background(today ? OL.ink : won ? OL.green : past ? OL.card : .clear, in: Circle())
            .accessibilityValue(won ? "Won" : "")
    }
}

/// Shown instead of the app until the morning challenge is done: alarm, challenge, then the win.
struct GateView: View {
    let challenge: ChallengeKind
    let wakeMinutes: Int
    let profile: UserProfile
    /// Keeps the gate on screen after it unlocks, while the win is shown.
    @Binding var celebrating: Bool

    @Environment(\.modelContext) private var context
    @Query private var results: [ChallengeResult]
    @State private var started: Date?
    #if DEBUG
    // Launch arg `-gateStep challenge|won`. Debug builds only.
    private let debugStep = UserDefaults.standard.string(forKey: "gateStep")
    #endif

    var body: some View {
        // The stack is what lets the dark screens turn the status bar white.
        NavigationStack {
            if celebrating {
                MorningWonView(stats: MorningStats(results: results)) { celebrating = false }
            } else if started == nil {
                AlarmScreen(wakeMinutes: wakeMinutes, week: profile.snapshot.currentWeekNumber,
                            challenge: challenge) { started = Date() }
            } else {
                ChallengeRunner(kind: challenge, wakeMinutes: wakeMinutes, done: finish, skip: skip,
                                close: { started = nil })
            }
        }
        #if DEBUG
        .onAppear {
            if debugStep == "challenge" { started = Date() }
            if debugStep == "won" { celebrating = true }
        }
        #endif
    }

    private func finish(_ kind: ChallengeKind) {
        guard !celebrating else { return }
        celebrating = true
        record(kind, success: true)
    }

    /// There must always be a way out: injuries, no camera, a bad morning.
    private func skip(_ kind: ChallengeKind) { record(kind, success: false) }

    private func record(_ kind: ChallengeKind, success: Bool) {
        Haptics.settle()
        context.insert(ChallengeResult(challenge: kind, success: success,
                                       durationSeconds: Date().timeIntervalSince(started ?? Date())))
        try? context.save() // On failure the result stays in the context, so the gate still opens.
    }
}

struct AlarmScreen: View {
    let wakeMinutes: Int
    let week: Int
    let challenge: ChallengeKind
    let start: () -> Void

    private var invitation: String {
        switch challenge {
        case .mathSprint: "Five sums"
        case .pushups: "Pushups"
        case .brushTeeth: "Brush your teeth"
        case .objectScan: RegisteredObject.load().map { "Find your \($0.name.lowercased())" } ?? "Find your object"
        case .walk: "A short walk"
        case .daylight: "Find some daylight"
        case .sentence: "One sentence"
        }
    }

    var body: some View {
        DarkScreen {
            backdropPhoto("BgMorning")
        } content: {
            VStack(spacing: 6) {
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day())).type(.option, .white)
                Text(String(format: "%d:%02d", wakeMinutes / 60, wakeMinutes % 60)).type(.hero, .white)
                Text("Week \(week.grouped) · day \(weekday)").type(.body, .white)
                Text("\(invitation), then your day starts.")
                    .type(.caption, .white)
            }
            .padding(.top, 50)
        } footer: {
            ButtonFooter { PrimaryButton("Start my challenge", action: start) }
        }
    }

    /// Monday is day 1.
    private var weekday: Int { (Calendar.current.component(.weekday, from: Date()) + 5) % 7 + 1 }
}

struct MathScreen: View {
    let wakeMinutes: Int
    let done: () -> Void
    let skip: () -> Void

    @State private var sprint = MathSprint(difficulty: MathScreen.difficulty)
    @State private var answer = ""

    private static var difficulty: MathSprint.Difficulty {
        MathSprint.Difficulty(stored: UserDefaults.standard.string(forKey: MathSprint.Difficulty.key))
    }

    var body: some View {
        Screen(photo: "BgMorning", spacing: 16) {
            HStack {
                Text("Good morning").type(.option)
                Spacer()
                HStack(spacing: 6) {
                    Icon("lock", 14)
                    Text(String(format: "%d:%02d", wakeMinutes / 60, wakeMinutes % 60)).type(.caption)
                }
                .padding(.init(top: 6, leading: 10, bottom: 6, trailing: 12))
                .softCard(radius: 15)
            }
            HStack(spacing: 6) {
                ForEach(0..<sprint.goal, id: \.self) { index in
                    Capsule().fill(index < sprint.completed ? OL.ink : OL.line).frame(height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(sprint.completed) of \(sprint.goal) done")
            Text("Wake your mind first. \(sprint.goal - sprint.completed) to go.").type(.body, OL.sub)
            VStack(spacing: 14) {
                Text(sprint.problem.text).type(.hero).minimumScaleFactor(0.7).lineLimit(1)
                Text(answer.isEmpty ? " " : answer).type(.title)
                    .frame(width: 200, height: 64)
                    .softCard()
                    .accessibilityLabel("Answer")
                    .accessibilityValue(answer)
            }
            .padding(.top, 18)
            .frame(maxWidth: .infinity)
            keypad.padding(.top, 14)
        } footer: {
            SkipButton(skip: skip)
        }
    }

    private var keypad: some View {
        VStack(spacing: 10) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["back", "0", "check"]], id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        Button { press(key) } label: {
                            Group {
                                switch key {
                                case "back": Icon("back", 24)
                                case "check": Icon("check", 24, .white)
                                default: Text(key).type(.h2)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 62)
                            .softCard(fill: key == "check" ? OL.ink : OL.card)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(key == "back" ? "Delete" : key == "check" ? "Check" : key)
                    }
                }
            }
        }
    }

    private func press(_ key: String) {
        switch key {
        case "back": answer = String(answer.dropLast())
        case "check":
            if let value = Int(answer), sprint.submit(value), sprint.isComplete { done() }
            answer = ""
        default:
            if answer.count < 4 { answer += key }
        }
    }
}

struct PushupScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void

    @State private var counter = PushupCounter(goal: 15)
    @State private var camera = PoseCamera()
    @State private var status = PoseCamera.Status.starting

    var body: some View {
        DarkScreen {
            if status == .running { CameraPreview(session: camera.session) } else { backdropPhoto("BgPushups") }
        } content: {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pushups").type(.option)
                        Text(hint).type(.caption, OL.muted)
                    }
                    Spacer()
                    Text("\(counter.completed) / \(counter.goal)").type(.title)
                }
                .padding(18)
                .card(radius: 20, shadow: 0)
                HStack(spacing: 3) {
                    ForEach(0..<counter.goal, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(index < counter.completed ? Color(hex: 0x9CBBA7) : .white)
                            .frame(height: 8)
                    }
                }
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                Text("Keep your whole body in frame").type(.caption, .white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .softCard(fill: OL.ink)
                SkipButton(color: .white, skip: skip)
            }
            .padding(.horizontal, 24)
        } footer: {
            ButtonFooter { PrimaryButton("Can’t today? Switch to math", action: switchToMath) }
        }
        .task {
            camera.onReading = { angle in
                let before = counter.completed
                counter.update(elbowAngle: angle)
                guard counter.completed > before else { return }
                Haptics.soft()
                if counter.isComplete { done() }
            }
            status = await camera.start()
        }
        .keepsAwake(status == .running)
        .onDisappear { camera.stop() }
    }

    private var hint: String {
        switch status {
        case .starting, .running: counter.isDown ? "Now push up" : "Go lower for it to count"
        case .denied: "Allow camera access in Settings"
        case .unavailable: "No camera available"
        }
    }
}

/// Brush teeth has no Figma screen, so it borrows the walk screen's ring.
struct TimedScreen: View {
    @State var task: TimedTask
    let done: () -> Void
    let skip: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var running = false

    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Screen(photo: "BgMorning", spacing: 18) {
            Text("Good morning").type(.option).frame(maxWidth: .infinity)
            Text("Brush your teeth").type(.title)
            Text("Two minutes and your day starts.").type(.body, OL.sub)
            Ring(progress: Double(task.completed) / Double(task.goal), diameter: 260) {
                Text(Duration.seconds(task.remaining).formatted(.time(pattern: .minuteSecond))).type(.hero)
            }
            .padding(.top, 30)
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter {
                PrimaryButton(running ? "Keep going" : "Start") { running = true }
                SkipButton(skip: skip)
            }
        }
        .onReceive(clock) { _ in
            // The clock only runs while the app is on screen.
            guard running, scenePhase == .active, !task.isComplete else { return }
            task.tick()
            if task.isComplete { done() }
        }
        .keepsAwake(running)
    }
}

struct MorningWonView: View {
    let stats: MorningStats
    let start: () -> Void

    var body: some View {
        Screen(photo: "BgMorning") {
            VStack(spacing: 10) {
                IconCircle(icon: "check", diameter: 76, iconSize: 38, fill: OL.green, color: .white)
                Text("You won the morning").type(.title)
                Text([stats.lastDuration.map(MorningStats.duration), "you’re up"]
                    .compactMap { $0 }.joined(separator: " · "))
                    .type(.body, OL.sub)
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity)
            MonthCard(stats: stats)
            Text("One missed day never breaks your streak.").type(.caption, OL.sub)
                .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter { PrimaryButton("Start my day", action: start) }
        }
    }
}

/// The alarm screen on its own, for looking at from a launch argument.
struct AlarmView: View {
    @Environment(Router.self) private var router

    var body: some View {
        AlarmScreen(wakeMinutes: 7 * 60, week: 1566, challenge: .mathSprint) { router.back() }
    }
}

struct ChooseChallengeView: View {
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var settings: [UserSettings]
    @State private var selection: ChallengeKind?
    @State private var hasObject = RegisteredObject.load() != nil
    @State private var registering = false
    @State private var trying = false
    @State private var saving = false
    @State private var accessOff = false

    private let options: [(ChallengeKind, String)] = [
        (.mathSprint, "5 sums · about 1 min"),
        (.pushups, "15 reps, counted by camera"),
        (.objectScan, "Find something you picked"),
        (.walk, "100 steps to get moving"),
        (.daylight, "Show the camera some daylight"),
        (.sentence, "What is today for?"),
        (.brushTeeth, "Two minutes on the clock"),
    ]

    private var current: ChallengeKind { selection ?? settings.first?.challenge ?? .mathSprint }
    private var needsObject: Bool { current == .objectScan && !hasObject }

    /// Before the wake time, a change already applies this morning.
    private var saveTitle: String {
        let past = MorningGate.isLocked(wakeMinutes: settings.first?.wakeMinutes ?? 7 * 60, attempts: [])
        return past ? "Set for tomorrow" : "Save"
    }

    var body: some View {
        Screen(photo: "BgMorning", spacing: 10) {
            HStack {
                Button { router.back() } label: {
                    Text("‹").type(.option).frame(width: 36, height: 36).background(OL.card, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back")
                Spacer()
            }
            .overlay { Text("Morning challenge").type(.option) }
            Text("How will you wake up?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            ForEach(options, id: \.0) { kind, detail in
                let selected = kind == current
                Button { selection = kind } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kind.title).type(.option, selected ? .white : OL.ink)
                            Text(detail).type(.caption, selected ? OL.line : OL.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(selected ? "✓" : "›").type(.option, selected ? .white : OL.muted)
                    }
                    .padding(14)
                    .softCard(fill: selected ? OL.ink : OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        } footer: {
            ButtonFooter {
                PrimaryButton(needsObject ? "Set up your object" : saveTitle) {
                    if needsObject { registering = true } else { save() }
                }
                HStack(spacing: 24) {
                    link("Try it now") { trying = true }
                    if current == .objectScan && hasObject { link("Pick a new object") { registering = true } }
                }
            }
        }
        .fullScreenCover(isPresented: $registering) {
            NavigationStack { ObjectSetupView { hasObject = true } }
        }
        .fullScreenCover(isPresented: $trying) {
            TryChallengeView(kind: current, wakeMinutes: settings.first?.wakeMinutes ?? 7 * 60)
        }
        .alert("Access is off", isPresented: $accessOff) {
            Button("OK") { router.back() }
        } message: {
            Text("Allow it in iOS Settings, or switch to math in the morning.")
        }
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).type(.caption, OL.sub).padding(.vertical, 8) }
            .buttonStyle(PressStyle())
    }

    private func save() {
        if let existing = settings.first {
            existing.challenge = current
        } else {
            context.insert(UserSettings(challenge: current))
        }
        try? context.save() // Autosave retries; the change is already in the context.
        guard !saving else { return }
        saving = true
        Task {
            if await ChallengeAccess.request(for: current) { router.back() } else { accessOff = true }
        }
    }
}

/// A challenge run for practice. Nothing is recorded.
private struct TryChallengeView: View {
    let kind: ChallengeKind
    let wakeMinutes: Int

    @Environment(\.dismiss) private var dismiss
    @State private var finished = false

    var body: some View {
        NavigationStack {
            if finished {
                Screen(photo: "BgMorning", alignment: .center) {
                    IconCircle(icon: "check", diameter: 76, iconSize: 38, fill: OL.green, color: .white)
                        .padding(.top, 60)
                    Text("That’s it").type(.title)
                    Text("This was a practice run, so nothing was recorded.").type(.body, OL.sub)
                        .multilineTextAlignment(.center)
                } footer: {
                    ButtonFooter { PrimaryButton("Done") { dismiss() } }
                }
            } else {
                ChallengeRunner(kind: kind, wakeMinutes: wakeMinutes, done: { _ in finished = true },
                                skip: { _ in dismiss() }, close: { dismiss() })
            }
        }
        .environment(\.isTrial, true)
    }
}
