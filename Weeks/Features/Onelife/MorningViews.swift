import SwiftUI
import SwiftData

/// Mornings derived from stored challenge results.
struct MorningStats {
    let results: [ChallengeResult]
    var now = Date()
    private let calendar = Calendar.current

    private var successes: [Date] { results.filter(\.success).map(\.date) }

    var streak: Int { Streak.current(successes: successes, now: now) }
    var best: Int { successes.map { Streak.current(successes: successes, now: $0) }.max() ?? 0 }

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
    @State private var override: ChallengeKind?
    #if DEBUG
    // Launch arg `-gateStep challenge|won`. Debug builds only.
    private let debugStep = UserDefaults.standard.string(forKey: "gateStep")
    #endif

    var body: some View {
        Group {
            if celebrating {
                MorningWonView(stats: MorningStats(results: results)) { celebrating = false }
            } else if started == nil {
                AlarmScreen(wakeMinutes: wakeMinutes, week: profile.snapshot.currentWeekNumber,
                            challenge: challenge) { started = Date() }
            } else {
                switch override ?? challenge {
                case .pushups:
                    PushupScreen(done: finish, switchToMath: { override = .mathSprint }, skip: skip)
                case .brushTeeth:
                    TimedScreen(task: .brushTeeth, done: finish, skip: skip)
                case .mathSprint, .qrScan:
                    MathScreen(wakeMinutes: wakeMinutes, done: finish, skip: skip)
                }
            }
        }
        #if DEBUG
        .onAppear {
            if debugStep == "challenge" { started = Date() }
            if debugStep == "won" { celebrating = true }
        }
        #endif
    }

    private func finish() {
        celebrating = true
        record(success: true)
    }

    /// There must always be a way out: injuries, no camera, a bad morning.
    private func skip() { record(success: false) }

    private func record(success: Bool) {
        Haptics.settle()
        context.insert(ChallengeResult(challenge: override ?? challenge, success: success,
                                       durationSeconds: Date().timeIntervalSince(started ?? Date())))
        try? context.save() // On failure the result stays in the context, so the gate still opens.
    }
}

struct SkipButton: View {
    var color = OL.sub
    let skip: () -> Void
    @State private var confirming = false

    var body: some View {
        Button { confirming = true } label: { Text("Skip today").type(.caption, color) }
            .buttonStyle(PressStyle())
            .padding(.vertical, 8)
            .confirmationDialog("Skip today's challenge?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Skip", action: skip)
            }
    }
}

/// A full-bleed photo or camera, darkened, behind white text.
private struct DarkScreen<Backdrop: View, Content: View, Footer: View>: View {
    @ViewBuilder var backdrop: Backdrop
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 14) {
            content
            Spacer(minLength: 0)
            footer
        }
        .padding(.top, 8)
        .background {
            Color.black
                .overlay { backdrop }
                .overlay { Color.black.opacity(0.35) }
                .clipped()
                .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

private func backdropPhoto(_ name: String) -> some View {
    Image("Photos/\(name)").resizable().scaledToFill().accessibilityHidden(true)
}

struct AlarmScreen: View {
    let wakeMinutes: Int
    let week: Int
    let challenge: ChallengeKind
    let start: () -> Void

    var body: some View {
        DarkScreen {
            backdropPhoto("BgMorning")
        } content: {
            VStack(spacing: 6) {
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day())).type(.option, .white)
                Text(String(format: "%d:%02d", wakeMinutes / 60, wakeMinutes % 60)).type(.hero, .white)
                Text("Week \(week.grouped) · day \(weekday)").type(.body, .white)
                Text("\(challenge == .mathSprint ? "Math" : challenge.title), then your apps open.")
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
        switch UserDefaults.standard.string(forKey: "mathDifficulty") {
        case "easy": .easy
        case "hard": .hard
        default: .medium
        }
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
            UIApplication.shared.isIdleTimerDisabled = status == .running
        }
        .onDisappear {
            camera.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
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
private struct TimedScreen: View {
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
            Text("Two minutes and your apps open.").type(.body, OL.sub)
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
        .onChange(of: running) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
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
                Text([stats.lastDuration.map(MorningStats.duration), "your apps are open"]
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
    @State private var unavailable = false

    /// Nil for the ones the app can't run yet.
    private let options: [(String, String, ChallengeKind?)] = [
        ("Mental math", "5 sums · about 1 min", .mathSprint),
        ("Pushups", "15 reps, counted by camera", .pushups),
        ("QR scan", "Scan the code in your bathroom", nil),
        ("Walk", "100 steps to get moving", nil),
        ("Daylight", "A photo of the sky", nil),
        ("One sentence", "What is today for?", nil),
    ]

    private var current: ChallengeKind { selection ?? settings.first?.challenge ?? .mathSprint }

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
            ForEach(options, id: \.0) { title, detail, kind in
                let selected = kind == current
                Button {
                    if let kind { selection = kind } else { unavailable = true }
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).type(.option, selected ? .white : OL.ink)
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
            ButtonFooter { PrimaryButton("Set for tomorrow", action: save) }
        }
        .alert("Not available yet.", isPresented: $unavailable) {}
    }

    private func save() {
        if let existing = settings.first {
            existing.challenge = current
        } else {
            context.insert(UserSettings(challenge: current))
        }
        try? context.save() // Autosave retries; the change is already in the context.
        router.back()
    }
}
