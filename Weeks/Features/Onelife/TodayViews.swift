import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    /// Redraws on return to the app, so "today" moves on overnight.
    @Environment(\.scenePhase) private var scenePhase
    @Query private var results: [ChallengeResult]
    @Query private var events: [PauseEvent]
    @Query(sort: \Moment.date, order: .reverse) private var moments: [Moment]

    /// Picked in onboarding, changed in Settings.
    @AppStorage("dailyGoalMinutes") private var dailyGoal = 60

    private var stats: MorningStats { MorningStats(results: results) }

    var body: some View {
        let stats = stats
        let week = PauseDay.days(events.map(\.sample), ending: stats.now)
        let today = week.last ?? PauseDay(date: stats.now)
        let busiest = week.map(\.total).max() ?? 0
        let minutes = today.chose * PauseStats.minutesPerChoice
        let goal = Double(minutes) / Double(dailyGoal)
        Screen(photo: "BgToday", spacing: 12) {
            HStack {
                Text("onelife").type(.title)
                Spacer()
                Button { router.push(.morningsWon) } label: {
                    HStack(spacing: 6) {
                        Icon("sun", 16, OL.green)
                        Text("\(stats.streak)").type(.option)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .softCard(radius: 19)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(stats.streak) day streak")
            }
            WeekStrip(stats: stats, firstDay: (results.map(\.date) + moments.map(\.date)).min())
            hero(minutes: minutes, progress: min(1, goal))
            HStack(spacing: 10) {
                stat("\(today.chose)", "chose life", share(today.chose, today.total), OL.coral, "pause") {
                    router.push(.weeklyRecap)
                }
                stat("\(today.total)", today.total == 1 ? "pause" : "pauses", share(today.total, busiest), OL.ink,
                     "check") { router.select(.pauses) }
                stat(TimeBack.text(minutes: dailyGoal), "daily goal", min(1, goal), OL.sun, "sun") {
                    router.push(.growMore)
                }
            }
            Text("Your moments today").type(.h2)
            todayRows(stats)
        } footer: {
            TabBar()
        }
    }

    private func share(_ part: Int, _ whole: Int) -> Double {
        whole > 0 ? Double(part) / Double(whole) : 0
    }

    /// Today's logged moments and the morning win, newest first.
    @ViewBuilder
    private func todayRows(_ stats: MorningStats) -> some View {
        let logged = moments.filter { Calendar.current.isDate($0.date, inSameDayAs: stats.now) }
        let win = results.filter { $0.success && Calendar.current.isDate($0.date, inSameDayAs: stats.now) }
            .min { $0.date < $1.date }
        if logged.isEmpty, win == nil {
            MomentRow(icon: "spark", title: "Nothing yet today", detail: "Tap + when you choose something.")
        }
        ForEach(logged.filter { $0.date >= win?.date ?? .distantPast }) { row($0) }
        if let win {
            MomentRow(icon: "sun", title: "Morning win done",
                      detail: [ChallengeKind(rawValue: win.challengeRaw)?.title, MorningStats.duration(win.durationSeconds)]
                          .compactMap { $0 }.joined(separator: " · "),
                      time: time(win.date))
        }
        ForEach(logged.filter { $0.date < win?.date ?? .distantPast }) { row($0) }
    }

    private func row(_ moment: Moment) -> some View {
        MomentRow(icon: moment.kind.icon, title: moment.title, detail: moment.detail, time: time(moment.date))
            .contextMenu {
                Button("Remove", role: .destructive) {
                    context.delete(moment)
                    try? context.save() // Autosave retries.
                }
            }
    }

    private func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    private func hero(minutes: Int, progress: Double) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(TimeBack.text(minutes: minutes)).type(.hero).lineLimit(1).minimumScaleFactor(0.6)
                Text("taken back today").type(.body, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityHint("An estimate: \(PauseStats.minutesPerChoice) minutes for each pause where you chose life")
            Ring(progress: progress, diameter: 96) { Icon("clock", 32.6) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .card(border: true, shadow: 0.05)
    }

    private func stat(_ value: String, _ label: String, _ progress: Double, _ color: Color, _ icon: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(value).type(.h2)
                Text(label).type(.caption, OL.muted)
                Ring(progress: progress, color: color, diameter: 56) { Icon(icon, 19) }
                    .frame(maxWidth: .infinity)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(border: true, shadow: 0.05)
        }
        .buttonStyle(PressStyle())
    }
}

extension PauseEvent {
    fileprivate var sample: PauseSample { PauseSample(date: date, appName: appName, outcome: outcome) }
}

/// The last seven days, with a ring per morning.
private struct WeekStrip: View {
    let stats: MorningStats
    /// The first day anything was recorded. Days before it were not missed.
    let firstDay: Date?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7) { index in
                if index > 0 { Spacer(minLength: 0) }
                day(Calendar.current.date(byAdding: .day, value: index - 6, to: stats.now) ?? stats.now,
                    today: index == 6)
            }
        }
    }

    private func day(_ date: Date, today: Bool) -> some View {
        let won = stats.won(date)
        let start = Calendar.current.startOfDay(for: firstDay ?? stats.now)
        let missed = !today && !won && date >= start
        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.narrow))).type(.small, today ? OL.muted : OL.sub)
            Text(date.formatted(.dateTime.day()))
                .type(.caption)
                .frame(width: 32, height: 32)
                .background(.white, in: Circle())
                .overlay {
                    Circle().strokeBorder(won ? OL.green : today ? OL.ink : OL.line,
                                          style: StrokeStyle(lineWidth: 2, dash: missed ? [3, 3] : []))
                }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 6)
        .softCard(radius: 14, fill: today ? OL.card : .clear)
        .accessibilityElement(children: .combine)
        .accessibilityValue(won ? "Done" : missed ? "Missed" : today ? "Today" : "")
    }
}

/// A moment the user chose, as a grey row.
struct MomentRow: View {
    let icon: String
    let title: String
    let detail: String
    var time: String?

    var body: some View {
        HStack(spacing: 12) {
            IconCircle(icon: icon, diameter: time == nil ? 36 : 40, iconSize: time == nil ? 18 : 20)
            VStack(alignment: .leading, spacing: time == nil ? 2 : 1) {
                Text(title).type(.option)
                Text(detail).type(time == nil ? .small : .caption, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let time { Text(time).type(.caption, OL.muted) }
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.vertical, time == nil ? 12 : 10)
        .softCard()
    }
}

struct WeeklyRecapView: View {
    @Environment(Router.self) private var router
    @Query private var events: [PauseEvent]
    @Query private var profiles: [UserProfile]

    private static let maxDots = 6

    var body: some View {
        let recap = PauseRecap(events.map(\.sample), now: Date())
        Screen(photo: "BgToday") {
            Text("Your week").type(.title)
            Text(subtitle(recap)).type(.body, OL.sub)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .bottom, spacing: 10) {
                    Text("\(recap.chose)").type(.hero)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(recap.chose == 1 ? "time you chose life" : "times you chose life").type(.option)
                        Text(recap.total == 0 ? "no pauses in the last 7 days"
                             : "out of \(recap.total) \(recap.total == 1 ? "pause" : "pauses")")
                            .type(.caption, OL.muted)
                    }
                    .padding(.bottom, 14)
                }
                chart(recap.days)
                HStack(spacing: 6) {
                    legend(OL.green, "Chose life")
                    legend(OL.line, "Opened anyway")
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            HStack(spacing: 10) {
                comparison(recap.change)
                stat(recap.strongest.flatMap { $0.date == recap.hardest?.date ? nil : $0 }.map { $0.date.formatted(.dateTime.weekday(.abbreviated)) } ?? "–",
                     "your strongest day", OL.ink)
            }
            advice(recap)
        } footer: {
            TabBar()
        }
    }

    private func subtitle(_ recap: PauseRecap) -> String {
        let first = recap.days.first?.date ?? Date()
        let last = recap.days.last?.date ?? Date()
        let dates = (first..<last).formatted(.interval.month(.abbreviated).day())
        guard let profile = profiles.first(where: \.onboardingComplete) else { return dates }
        return "Week \(profile.snapshot.currentWeekNumber.grouped) · \(dates)"
    }

    @ViewBuilder
    private func advice(_ recap: PauseRecap) -> some View {
        if let day = recap.hardest, let app = recap.hardestApp {
            note("\(day.date.formatted(.dateTime.weekday(.wide))) was your hardest",
                 "Want a tighter limit on \(app)?") { router.push(.editLimit(app)) }
        } else if recap.total > 0 {
            note("Nothing opened anyway", "Every pause this week, you chose life.", action: nil)
        } else {
            note("No pauses yet", "Choose which apps to pause.") { router.select(.pauses) }
        }
    }

    private func note(_ title: String, _ detail: String, action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).type(.option, OL.green)
                Text(detail).type(.caption, OL.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(fill: OL.greenTint)
        }
        .buttonStyle(PressStyle())
        .allowsHitTesting(action != nil)
    }

    /// One dot per pause. Busy weeks are scaled so the tallest day still fits.
    private func chart(_ days: [PauseDay]) -> some View {
        let tallest = days.map(\.total).max() ?? 0
        let scale = tallest > Self.maxDots ? Double(Self.maxDots) / Double(tallest) : 1
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(days.indices, id: \.self) { index in
                if index > 0 { Spacer(minLength: 0) }
                let total = Int((Double(days[index].total) * scale).rounded())
                let opened = min(total, Int((Double(days[index].opened) * scale).rounded(.up)))
                VStack(spacing: 4) {
                    ForEach(0..<total, id: \.self) { dot in
                        Circle().fill(dot < opened ? OL.line : OL.green).frame(width: 18, height: 18)
                    }
                    Text(days[index].date.formatted(.dateTime.weekday(.narrow))).type(.small, OL.muted)
                }
                .frame(minWidth: 18)
            }
        }
        .frame(height: 150, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pauses per day")
        .accessibilityValue(days.map {
            "\($0.date.formatted(.dateTime.weekday(.wide))): chose life \($0.chose) of \($0.total)"
        }.joined(separator: ", "))
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).type(.small, OL.muted)
        }
    }

    private func comparison(_ change: Int?) -> some View {
        guard let change else { return stat("–", "no week before yet", OL.ink) }
        if change == 0 { return stat("0", "same as last week", OL.ink) }
        return change > 0 ? stat("+\(change)", "more than last week", OL.green)
            : stat("\(-change)", "fewer than last week", OL.ink)
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).type(.h2, color)
            Text(label).type(.small, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard()
    }
}

/// A goal picked on Grow more, to log a moment against.
private struct GoalChoice: Identifiable {
    let id: String
}

struct GrowMoreView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [UserProfile]
    @Query(sort: \Moment.date, order: .reverse) private var moments: [Moment]
    @State private var logging: GoalChoice?
    @State private var choosing = false

    private var profile: UserProfile? { profiles.first(where: \.onboardingComplete) }

    var body: some View {
        let now = Date()
        let week = profile.map {
            LifeMath.dateRange(week: LifeMath.weeksLived(birthdate: $0.birthdate, now: now), birthdate: $0.birthdate)
        }
        let thisWeek = moments.filter { moment in week.map { moment.date >= $0.start && moment.date < $0.end } ?? false }
        let logged = thisWeek.map { (kind: $0.kind, goal: $0.goal) }
        let goals = (profile?.wantMore ?? []).map {
            (option: $0, done: Goals.progress(for: $0, moments: logged), target: Goals.weeklyTarget(for: $0))
        }
        Screen(photo: "BgToday") {
            HStack {
                Text("Grow more of").type(.title)
                Spacer()
                Button { choosing = true } label: {
                    IconCircle(icon: "plus", diameter: 36, iconSize: 18, fill: OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Choose what to grow")
            }
            if goals.isEmpty {
                Text("Nothing chosen yet. Pick what you want more of.").type(.body, OL.sub)
                PrimaryButton("Choose") { choosing = true }
            } else {
                Text("The things you said matter. This week:").type(.body, OL.sub)
            }
            ForEach(Array(goals.enumerated()), id: \.element.option) { index, item in
                Button { logging = GoalChoice(id: item.option) } label: {
                    goal(item.option, latest: thisWeek.first { $0.goal == item.option }, item.done, item.target,
                         [OL.coral, OL.green, OL.sun][index % 3])
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Logs a moment")
                .contextMenu {
                    if let latest = thisWeek.first(where: { $0.goal == item.option }) {
                        Button("Remove last", role: .destructive) { remove(latest) }
                    }
                }
            }
            smallStep(goals, now: now)
        } footer: {
            TabBar()
        }
        .fullScreenCover(item: $logging) { LogMomentView(goal: $0.id) }
        .sheet(isPresented: $choosing) {
            if let profile { GrowChoices(profile: profile) }
        }
    }

    @ViewBuilder
    private func smallStep(_ goals: [(option: String, done: Int, target: Int)], now: Date) -> some View {
        let done = moments.first {
            $0.detail == SmallStep.detail && Calendar.current.isDate($0.date, inSameDayAs: now)
        }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: now) ?? 0
        let pick = SmallStep.pick(goals, day: day)
        if let title = done?.title ?? pick?.title {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("One small step for today").type(.small, OL.muted)
                    Text(title).type(.option)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    if let done {
                        remove(done)
                    } else if let pick {
                        context.insert(Moment(kind: Goals.kind(for: pick.option), title: pick.title,
                                              detail: SmallStep.detail, goal: pick.option))
                        try? context.save() // Autosave retries.
                        Haptics.soft()
                    }
                } label: {
                    IconCircle(icon: "check", diameter: 36, iconSize: 18,
                               fill: done != nil ? OL.green : OL.ink, color: .white)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(done != nil ? "Done. Tap to undo" : "Mark as done")
            }
            .padding(16)
            .softCard()
        }
    }

    private func remove(_ moment: Moment) {
        context.delete(moment)
        try? context.save() // Autosave retries.
    }

    private func goal(_ option: String, latest: Moment?, _ done: Int, _ total: Int, _ color: Color) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                IconCircle(icon: icon(option), diameter: 42, iconSize: 21, fill: OL.card)
                VStack(alignment: .leading, spacing: 3) {
                    Text(option).type(.option)
                    Text(latest?.title ?? (done >= total ? "Done for this week" : "Tap when you do it"))
                        .type(.caption, OL.muted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(done) / \(total)").type(.h2)
            }
            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { Capsule().fill($0 < done ? color : OL.line).frame(height: 8) }
            }
        }
        .padding(18)
        .card()
    }

    private func icon(_ option: String) -> String {
        switch option {
        case "Friendships": "chat"
        case "Family": "users"
        case "Building": "tool"
        default: Goals.kind(for: option).icon
        }
    }
}

/// Figma has no screen for changing the goals, so this is a short sheet of the same chips as Settings.
private struct GrowChoices: View {
    let profile: UserProfile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var selection: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("More of").type(.h2)
            Chips(options: WantMore.options, selection: $selection)
            Spacer(minLength: 0)
            PrimaryButton("Save") {
                let offered = WantMore.options
                profile.wantMore = offered.filter(selection.contains) + selection.subtracting(offered).sorted()
                try? context.save() // Autosave retries.
                dismiss()
            }
        }
        .padding(24)
        .presentationDetents([.medium])
        .presentationBackground(.white)
        .onAppear { selection = Set(profile.wantMore) }
    }
}

struct MorningsWonView: View {
    @Environment(Router.self) private var router
    @Query private var results: [ChallengeResult]
    @AppStorage("morningGateEnabled") private var gateEnabled = false

    var body: some View {
        let stats = MorningStats(results: results)
        let month = stats.thisMonth
        let average = month.isEmpty ? nil : month.map(\.durationSeconds).reduce(0, +) / Double(month.count)
        Screen(photo: "BgToday", spacing: 12) {
            Text("Mornings won").type(.title)
            Text(stats.best == 0 ? "No mornings won yet"
                 : "\(stats.streak) day streak · best so far \(stats.best)").type(.body, OL.sub)
            MonthCard(stats: stats)
            HStack(spacing: 10) {
                stat("\(month.count)",
                     "\(month.count == 1 ? "morning" : "mornings") in \(stats.now.formatted(.dateTime.month(.wide)))")
                stat(average.map(MorningStats.duration) ?? "–", "average to get up")
            }
            if !gateEnabled {
                Button { router.select(.settings) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("The morning challenge is off").type(.option, OL.green)
                        Text("Turn it on in Settings to start winning mornings.").type(.caption, OL.muted)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .softCard(fill: OL.greenTint)
                }
                .buttonStyle(PressStyle())
            }
        } footer: {
            TabBar()
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).type(.h2)
            Text(label).type(.small, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 18)
    }
}

struct LogMomentView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @State private var kind: MomentKind
    @State private var goal: String?
    @State private var text = ""

    /// `goal` preselects what the moment counts toward.
    init(goal: String? = nil) {
        _goal = State(initialValue: goal)
        _kind = State(initialValue: goal.map(Goals.kind) ?? .reachedOut)
    }

    /// The user's goals this kind of moment could count toward.
    private var matching: [String] {
        (profiles.first(where: \.onboardingComplete)?.wantMore ?? []).filter { Goals.kind(for: $0) == kind }
    }

    var body: some View {
        Screen(photo: "BgToday") {
            CloseButton { dismiss() }
            Text("What did you just choose?").type(.title)
            Text("Small moments count. They fill in your week.").type(.body, OL.sub)
            ForEach(MomentKind.allCases, id: \.self) { choice in
                let selected = kind == choice
                Button {
                    if kind != choice { goal = nil }
                    kind = choice
                } label: {
                    HStack(spacing: 14) {
                        IconCircle(icon: choice.icon)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(choice.title).type(.option, selected ? .white : OL.ink)
                            Text(choice.detail).type(.small, selected ? OL.line : OL.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .softCard(fill: selected ? OL.ink : OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            TextField("What was it? (optional)", text: $text)
                .font(.system(size: TextStyle.body.size))
                .tint(OL.green)
                .submitLabel(.done)
                .padding(18)
                .card(radius: 18)
            if matching.count > 1 {
                Text("Counts toward").type(.caption, OL.muted)
                // One at a time. None chosen counts toward each of them.
                Chips(options: matching, selection: Binding(
                    get: { Set([goal].compactMap { $0 }) },
                    set: { new in goal = new.first { $0 != goal } }
                ))
            }
        } footer: {
            ButtonFooter { PrimaryButton("Add to this week", action: save) }
        }
    }

    private func save() {
        let written = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = matching
        let counted = goal.flatMap { matching.contains($0) ? $0 : nil } ?? (matching.count == 1 ? matching[0] : nil)
        context.insert(Moment(kind: kind, title: written.isEmpty ? kind.title : written,
                              detail: written.isEmpty ? kind.detail : kind.title, goal: counted))
        try? context.save() // Autosave retries; the moment is already in the context.
        Haptics.soft()
        dismiss()
    }
}

/// The round grey X at the top of a sheet-like screen.
struct CloseButton: View {
    var icon = "x"
    var action: () -> Void

    var body: some View {
        Button(action: action) { IconCircle(icon: icon, diameter: 36, iconSize: 18, fill: OL.card) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(icon == "x" ? "Close" : "Back")
    }
}
