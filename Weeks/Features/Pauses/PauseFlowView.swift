import SwiftUI
import SwiftData

/// Shield, breathe, own it, choose, then either "you chose life" or a limit.
struct PauseFlowView: View {
    enum Step: String { case shield, breathe, own, choose, chose, limit, switchBack }

    /// The app being paused. Empty takes it from the route.
    var name = ""

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query private var rules: [PauseRule]
    @Query private var events: [PauseEvent]
    @Query private var profiles: [UserProfile]
    @AppStorage(PauseRequest.stampKey) private var requestStamp = 0.0
    #if DEBUG
    // Launch arg `-pauseStep shield|breathe|own|choose|chose|limit`. Debug builds only.
    @State private var step = UserDefaults.standard.string(forKey: "pauseStep").flatMap(Step.init) ?? .shield
    #else
    @State private var step = Step.shield
    #endif
    @State private var routed = ""
    @State private var seconds: Int?
    @State private var reason: Int?
    @State private var line = ""
    @State private var choice = 0
    @State private var minutes = 5.0

    private static let reasons = [("msg", "Reply to someone"), ("book", "Look something up"),
                                  ("clock", "I’m bored"), ("x", "Honestly, no reason")]

    var body: some View {
        Group {
            switch step {
            case .shield: shield
            case .breathe: breathe
            case .own: own
            case .choose: choose
            case .chose: chose
            case .limit: limit
            case .switchBack: switchBack
            }
        }
        .animation(.easeInOut, value: step)
        .onAppear { routed = app }
        .onChange(of: requestStamp) {
            (step, seconds, reason, line, choice, minutes) = (.shield, nil, nil, "", 0, 5)
        }
    }

    // MARK: - Data

    private var app: String {
        if !name.isEmpty { return name }
        if !routed.isEmpty { return routed }
        if case .pauseFlow(let routedName) = router.path.last { return routedName }
        return "This app"
    }

    private var rule: PauseRule? { PauseApps.rule(named: app, in: rules) }
    private var delay: Int { rule?.delaySeconds ?? 6 }

    private var standing: PauseStanding {
        .current(limit: rule?.dailyLimitMinutes ?? 0,
                 used: PauseHistory.minutesAllowed(app, events: events),
                 askToOwnIt: rule?.askToOwnIt ?? true,
                 windDown: .stored())
    }

    private var today: [PauseEvent] { events.filter { Calendar.current.isDateInToday($0.date) } }
    private var appDates: [Date] {
        events.filter { PauseApps.id($0.appName) == PauseApps.id(app) }.map(\.date)
    }
    private var ideas: [PauseIdea] { PauseIdea.ideas(for: profiles.first?.wantMore ?? []) }

    private var reasonText: String {
        let written = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let picked = reason.map { Self.reasons[$0].1 } ?? ""
        return [picked, written].filter { !$0.isEmpty }.joined(separator: ": ")
    }

    private func record(_ outcome: PauseOutcome, minutes: Int = 0) {
        context.insert(PauseEvent(appName: app, reason: reasonText, outcome: outcome, minutes: minutes))
        try? context.save()
    }

    private func close() {
        record(.closed)
        router.back()
    }

    private func doInstead() {
        let idea = ideas[min(choice, ideas.count - 1)]
        context.insert(Moment(kind: idea.kind, title: idea.title, detail: "Chose this over \(app)", goal: idea.goal))
        record(.chose)
        step = .chose
    }

    private func open(_ allowed: Int) {
        record(.opened, minutes: allowed)
        PauseAllowances().grant(app, minutes: allowed)
        minutes = Double(allowed)
        guard let url = PauseApps.url(for: app) else {
            step = .switchBack
            return
        }
        openURL(url) { opened in
            if opened { router.back() } else { step = .switchBack }
        }
    }

    // MARK: - Steps

    private var shield: some View {
        Screen(spacing: 12, alignment: .center, scrolls: false) {
            Spacer()
            IconCircle(icon: "pause", diameter: 88, iconSize: 44, fill: OL.ink, color: .white)
            Color.clear.frame(height: 8)
            Text("\(app) is paused").type(.title).multilineTextAlignment(.center)
            Text("You asked Onelife to step in. Take a moment before you open it.")
                .type(.body, OL.muted).multilineTextAlignment(.center)
            Spacer()
        } footer: {
            ButtonFooter {
                PrimaryButton("Take a moment") { step = .breathe }
                Button(action: close) {
                    Text("Not now, close it").type(.option)
                        .frame(maxWidth: .infinity)
                        .frame(height: 59)
                        .overlay(Capsule().strokeBorder(OL.ink, lineWidth: 1.5))
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private var breathe: some View {
        let left = seconds ?? delay
        return Screen(photo: "BgPauses", spacing: 12, alignment: .center, scrolls: false) {
            Color.clear.frame(height: 24)
            Text("Breathe first").type(.title)
            Text("The app can wait \(delay) seconds.").type(.body, OL.sub)
            Color.clear.frame(height: 56)
            BreathingRings(progress: Double(delay - left) / Double(max(1, delay))) { Text("\(left)").type(.hero) }
        } footer: {
            Button(action: close) { Text("Close \(app)").type(.caption, OL.sub).frame(minHeight: 44).contentShape(Rectangle()) }
                .buttonStyle(PressStyle())
                .padding(.vertical, 8)
        }
        .task {
            var remaining = seconds ?? delay
            while remaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                remaining -= 1
                seconds = remaining
            }
            step = .own
        }
    }

    private var own: some View {
        let count = appDates.filter { Calendar.current.isDateInToday($0) }.count + 1
        // Today's bar includes this pause, which isn't recorded yet.
        var week = PauseHistory.daily(appDates)
        week[week.count - 1] += 1
        let tallest = max(1, week.max() ?? 1)
        let needsLine = if case .ownIt = standing { true } else { false }
        let missingLine = needsLine && line.trimmingCharacters(in: .whitespaces).isEmpty

        return Screen(photo: "BgPauses", spacing: 12) {
            Text("Be honest. What is this for?").type(.title)
            Text(count == 1 ? "This is your first time reaching for \(app) today."
                            : "You have reached for \(app) \(count) times today.")
                .type(.body, OL.sub)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Self.ordinal(count)).type(.title)
                    Text("pause today").type(.caption, OL.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(Array(week.enumerated()), id: \.offset) { index, value in
                        RoundedRectangle(cornerRadius: 4).fill(index == week.count - 1 ? OL.coral : OL.line)
                            .frame(width: 11, height: max(4, 48 * CGFloat(value) / CGFloat(tallest)))
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(16)
            .card(border: true, shadow: 0.05)
            ForEach(Array(Self.reasons.enumerated()), id: \.offset) { index, item in
                let selected = reason == index
                Button { reason = index } label: {
                    HStack(spacing: 14) {
                        IconCircle(icon: item.0)
                        Text(item.1).type(.option, selected ? .white : OL.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .softCard(fill: selected ? OL.ink : OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if needsLine {
                Text("Your time for today is used up. Write one line.").type(.caption, OL.coral)
                TextField("I need it because…", text: $line)
                    .font(.system(size: TextStyle.option.size, weight: .semibold))
                    .foregroundStyle(OL.ink)
                    .tint(OL.green)
                    .padding(18)
                    .softCard()
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("Continue") { step = .choose }
                    .disabled(missingLine)
                    .opacity(missingLine ? 0.4 : 1)
                Button(action: close) { Text("Close \(app)").type(.caption, OL.sub).frame(minHeight: 44).contentShape(Rectangle()) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private var choose: some View {
        Screen(photo: "BgPauses", spacing: 12) {
            Text(reason == 2 ? "Bored is a good moment" : "Something better?")
                .type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Spend it on something you said you wanted.").type(.body, OL.sub)
            Color.clear.frame(height: 4)
            ForEach(Array(ideas.enumerated()), id: \.offset) { index, idea in
                let selected = choice == index
                Button { choice = index } label: {
                    HStack(spacing: 14) {
                        IconCircle(icon: idea.icon, diameter: 44, iconSize: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(idea.title).type(.option)
                            Text(idea.detail).type(.caption, OL.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .softCard(radius: 20, fill: selected ? OL.greenTint : OL.card)
                    .overlay {
                        if selected { RoundedRectangle(cornerRadius: 20).strokeBorder(OL.green, lineWidth: 2) }
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if standing == .closedForToday {
                Text("Your time for \(app) is used up. It opens again tomorrow.").type(.caption, OL.coral)
            } else if standing == .windDown {
                Text("It’s wind down, until \(WindDown.clock(WindDown.stored().end)).").type(.caption, OL.coral)
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("Do this instead", action: doInstead)
                Button {
                    if standing.allowsOpening { step = .limit } else { close() }
                } label: {
                    Text(standing.allowsOpening ? "I still want to open \(app)" : "Close \(app)").type(.caption, OL.sub).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private var chose: some View {
        let good = today.filter(\.outcome.choseLife).count
        return Screen(photo: "BgPauses", spacing: 12, alignment: .center, scrolls: false) {
            Spacer()
            Ring(progress: Double(good) / Double(max(1, today.count)), diameter: 200) { Icon("check", 68) }
            Color.clear.frame(height: 16)
            Text("You chose your life").type(.title)
            Text("That was yours. Not the feed’s.").type(.body, OL.sub)
            Color.clear.frame(height: 8)
            HStack(spacing: 12) {
                stat("+\(PauseStats.minutesPerChoice)m", "taken back, roughly")
                stat("\(good)", good == 1 ? "good choice today" : "good choices today")
            }
            Spacer()
        } footer: {
            ButtonFooter { PrimaryButton("Done") { router.back() } }
        }
    }

    private var limit: some View {
        let range: Int
        let owned: Bool
        switch standing {
        case .open(let most): (range, owned) = (most, false)
        case .ownIt(let fixed): (range, owned) = (fixed, true)
        case .closedForToday, .windDown: (range, owned) = (0, false)
        }
        let picked = owned ? range : min(max(1, Int(minutes)), range)

        return Screen(photo: "BgPauses", spacing: 12) {
            Text("Your call. Set the limit.").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Onelife pauses it again the next time you open it after that.").type(.body, OL.sub)
            VStack(spacing: 12) {
                Color.clear.frame(height: 40)
                Text("\(picked) min").type(.hero)
                Text("on \(app)").type(.body, OL.sub)
                Color.clear.frame(height: 16)
                if !owned, range > 1 {
                    VStack(spacing: 10) {
                        OLSlider(value: $minutes, range: 1...Double(range), trackHeight: 8, knob: 28,
                                 knobBorder: OL.ink, label: "Minutes")
                        HStack {
                            Text("1 min").type(.caption, OL.muted)
                            Spacer()
                            Text("\(range) min").type(.caption, OL.muted)
                        }
                    }
                    .padding(16)
                    .softCard(radius: 20)
                    Color.clear.frame(height: 16)
                }
                Text("Spend these minutes on purpose.").type(.caption, OL.sub)
            }
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter {
                if range > 0 {
                    PrimaryButton(picked == 1 ? "Open for 1 minute" : "Open for \(picked) minutes") { open(picked) }
                }
                Button(action: close) { Text("Never mind, close it").type(.caption, OL.sub).frame(minHeight: 44).contentShape(Rectangle()) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    /// Shown when Onelife can't open the app itself.
    private var switchBack: some View {
        Screen(photo: "BgPauses", spacing: 12, alignment: .center, scrolls: false) {
            Spacer()
            IconCircle(icon: "clock", diameter: 88, iconSize: 44)
            Text("Switch to \(app)").type(.title).multilineTextAlignment(.center)
            Text("It won’t be paused for the next \(Int(minutes)) min.")
                .type(.body, OL.sub).multilineTextAlignment(.center)
            Spacer()
        } footer: {
            ButtonFooter { PrimaryButton("Done") { router.back() } }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).type(.title, OL.green)
            Text(label).type(.caption, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .card(border: true, shadow: 0.05)
    }

    private static func ordinal(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: number as NSNumber) ?? "\(number)"
    }
}
