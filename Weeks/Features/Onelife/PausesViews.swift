import SwiftUI
import SwiftData

// Website blocking and the morning gate switch are real. App limits, wind down and the pause
// flow are placeholders: limiting apps needs the Family Controls entitlement and an extension.

struct PausesView: View {
    private enum Tab { case apps, websites }

    @Environment(Router.self) private var router
    #if DEBUG
    // Launch arg `-segment websites`. Debug builds only.
    @State private var tab: Tab = UserDefaults.standard.string(forKey: "segment") == "websites" ? .websites : .apps
    #else
    @State private var tab = Tab.apps
    #endif
    @State private var instagram = true
    @State private var tiktok = true
    @State private var youtube = false
    @State private var windDown = true
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @Query private var settings: [UserSettings]

    var body: some View {
        Screen(photo: "BgPauses", spacing: 8) {
            Text("Pauses").type(.title)
            Text("Where Onelife steps in").type(.body, OL.sub)
            Segments(options: [(Tab.apps, "Apps"), (Tab.websites, "Websites")], selection: $tab)
            switch tab {
            case .apps: apps
            case .websites: WebsitesList()
            }
        } footer: {
            TabBar()
        }
    }

    @ViewBuilder
    private var apps: some View {
        app("I", "Instagram", "Pause first · 45 min a day", $instagram)
        app("T", "TikTok", "Pause first · 30 min a day", $tiktok)
        app("Y", "YouTube", "Pause first · no limit", $youtube)
        Text("+  Choose apps").type(.option)
            .frame(maxWidth: .infinity)
            .padding(14)
            .softCard()
        Text("Protected times").type(.h2).padding(.top, 10)
        PauseRow(title: "Morning gate", detail: "Challenge first · \(wakeText)", grey: true, isOn: $gateEnabled) {
            IconCircle(icon: "sun")
        } open: {
            router.push(.chooseChallenge)
        }
        PauseRow(title: "Wind down", detail: "Quiet from 22:30 to 7:00", grey: true, isOn: $windDown) {
            IconCircle(icon: "moon")
        }
    }

    private var wakeText: String {
        let minutes = settings.first?.wakeMinutes ?? 7 * 60
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private func app(_ letter: String, _ name: String, _ detail: String, _ isOn: Binding<Bool>) -> some View {
        PauseRow(title: name, detail: detail, isOn: isOn) {
            LetterTile(letter: letter)
        } open: {
            router.push(.editLimit)
        }
    }
}

struct LetterTile: View {
    let letter: String

    var body: some View {
        Text(letter).type(.option)
            .frame(width: 40, height: 40)
            .softCard(radius: 10)
    }
}

/// A leading tile, two lines and a trailing control.
struct PauseRow<Leading: View, Trailing: View>: View {
    let title: String
    let detail: String
    var grey = false
    var open: (() -> Void)?
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        let row = HStack(spacing: 12) {
            Button { open?() } label: {
                HStack(spacing: 12) {
                    leading
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).type(.option)
                        Text(detail).type(.caption, OL.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(PressStyle())
            .allowsHitTesting(open != nil)
            trailing
        }
        .padding(14)

        if grey { row.softCard() } else { row.card(radius: 18) }
    }
}

extension PauseRow where Trailing == AnyView {
    init(title: String, detail: String, grey: Bool = false, isOn: Binding<Bool>,
         @ViewBuilder leading: () -> Leading, open: (() -> Void)? = nil) {
        self.init(title: title, detail: detail, grey: grey, open: open, leading: leading) {
            AnyView(Toggle(isOn: isOn) { EmptyView() }.toggleStyle(SwitchStyle()).accessibilityLabel(title))
        }
    }
}

private struct WebsitesList: View {
    @Environment(Router.self) private var router
    @AppStorage(Blocklist.storageKey) private var stored = ""
    @AppStorage(Blocklist.enabledKey) private var enabled = false
    @AppStorage(Blocklist.modeKey) private var mode = Blocklist.Mode.untilChallenge
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @State private var authorized = WebBlocker.isAuthorized
    @State private var accessFailed = false

    private var list: Blocklist { Blocklist(stored: stored) }

    var body: some View {
        VStack(spacing: 8) {
            PauseRow(title: "Block these sites",
                     detail: authorized ? "Using Screen Time" : "Needs Screen Time access",
                     isOn: Binding(get: { enabled }, set: { setEnabled($0) })) {
                LetterTile(letter: "⊘")
            }
            Segments(options: [(Blocklist.Mode.untilChallenge, "Until challenge"), (.always, "Always")],
                     selection: $mode, height: 37)
            if mode == .untilChallenge {
                Text("The block starts when you open the app after your wake time.")
                    .type(.caption, OL.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Blocked websites").type(.h2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
            ForEach(list.domains, id: \.self) { domain in
                PauseRow(title: domain, detail: Blocklist.status(enabled: enabled, authorized: authorized,
                                                                  mode: mode, gateEnabled: gateEnabled)) {
                    LetterTile(letter: String(domain.prefix(1)).uppercased())
                } trailing: {
                    Button { edit { $0.remove(domain) } } label: {
                        IconCircle(icon: "close", diameter: 36, iconSize: 14, fill: OL.card)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Remove \(domain)")
                }
            }
            Button { router.push(.addWebsite) } label: {
                Text("+  Add a website").type(.option)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .softCard()
            }
            .buttonStyle(PressStyle())
            FlowLayout(spacing: 8) {
                ForEach(Blocklist.suggestions.filter { !list.domains.contains($0) }.prefix(3), id: \.self) { domain in
                    Button { edit { $0.add(domain) } } label: {
                        Text("+ \(domain)").type(TextStyle(size: 13, weight: .medium, lineHeight: 22))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .softCard()
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { authorized = WebBlocker.isAuthorized }
        .alert("Screen Time access isn't available.", isPresented: $accessFailed) {} message: {
            Text("It may have been declined, or this build lacks the Family Controls capability.")
        }
    }

    private func edit(_ change: (inout Blocklist) -> Void) {
        var copy = list
        change(&copy)
        stored = copy.stored
    }

    private func setEnabled(_ on: Bool) {
        enabled = on
        guard on, !authorized else { return }
        Task {
            do { try await WebBlocker.requestAccess() } catch { accessFailed = true }
            authorized = WebBlocker.isAuthorized
            if !authorized { enabled = false }
            // The gate is not locked while this screen is open, so only "Always" applies now.
            WebBlocker.apply(list.active(enabled: enabled, mode: mode, gateLocked: false))
        }
    }
}

struct AddWebsiteView: View {
    @Environment(Router.self) private var router
    @AppStorage(Blocklist.storageKey) private var stored = ""
    @AppStorage(Blocklist.enabledKey) private var enabled = false
    @AppStorage(Blocklist.modeKey) private var mode = Blocklist.Mode.untilChallenge
    @State private var input = ""
    @State private var invalid = false

    var body: some View {
        Screen(photo: "BgPauses") {
            HStack {
                Button { router.back() } label: {
                    Text("×").type(.option)
                        .frame(width: 36, height: 36)
                        .background(OL.card, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close")
                Spacer()
            }
            .overlay { Text("Add a website").type(.option) }
            Text("Which site pulls you in?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            TextField("netflix.com", text: $input)
                .font(.system(size: TextStyle.option.size, weight: .semibold))
                .foregroundStyle(OL.ink)
                .tint(OL.green)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(18)
                .softCard()
            if invalid {
                Text("Enter an address like example.com. The list holds \(Blocklist.limit).")
                    .type(.caption, OL.coral)
            }
            Text("Common ones").type(.caption, OL.sub)
            FlowLayout(spacing: 8) {
                ForEach(["facebook.com", "snapchat.com", "twitch.tv", "pinterest.com", "threads.net", "9gag.com"], id: \.self) { domain in
                    Button { input = domain } label: {
                        Text("+ \(domain)").type(.caption)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .softCard(radius: 19)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            Text("When should it be blocked?").type(.option)
            choice("Always", "Until you switch it off", .always)
            choice("Only in protected times", "Until the morning challenge is done", .untilChallenge)
        } footer: {
            ButtonFooter { PrimaryButton("Block this site", action: add) }
        }
    }

    private func choice(_ title: String, _ detail: String, _ value: Blocklist.Mode) -> some View {
        let selected = mode == value
        return Button { mode = value } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).type(.option, selected ? .white : OL.ink)
                Text(detail).type(.caption, selected ? OL.line : OL.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(fill: selected ? OL.ink : OL.card)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func add() {
        var list = Blocklist(stored: stored)
        invalid = !list.add(input)
        guard !invalid else { return }
        stored = list.stored
        // "Block this site" means on, so ask for access now. The list shows if it isn't blocked.
        Task {
            try? await WebBlocker.requestAccess()
            guard WebBlocker.isAuthorized else { return }
            enabled = true
            WebBlocker.apply(list.active(enabled: true, mode: mode, gateLocked: false))
        }
        router.back()
    }
}

struct EditLimitView: View {
    @Environment(Router.self) private var router
    @State private var minutes = 45.0
    @State private var delay = 6
    @State private var askToOwnIt = true

    var body: some View {
        Screen(photo: "BgPauses", spacing: 16) {
            TitleBar(title: "Instagram") { router.back() }
            Text("How much is enough?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            VStack(spacing: 18) {
                Text("\(Int(minutes))m").type(.hero)
                Text("a day").type(.caption, OL.muted)
                OLSlider(value: $minutes, range: 0...120, step: 5, knob: 28, label: "Minutes a day")
                    .frame(width: 300)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .softCard(radius: 22)
            Text("Pause before it opens").type(.option)
            Segments(options: [(3, "3 sec"), (6, "6 sec"), (10, "10 sec")], selection: $delay, height: 37)
            Text("When the time is used up").type(.option)
            option("Ask me to own it", "Write one line, then 5 more minutes", selected: askToOwnIt) { askToOwnIt = true }
            option("Close it for today", "Opens again tomorrow", selected: !askToOwnIt) { askToOwnIt = false }
        } footer: {
            ButtonFooter { PrimaryButton("Save limit") { router.back() } }
        }
    }

    private func option(_ title: String, _ detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).type(.option, selected ? .white : OL.ink)
                    Text(detail).type(.caption, selected ? OL.line : OL.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if selected { Icon("check", 20, .white) }
            }
            .padding(14)
            .softCard(fill: selected ? OL.ink : OL.card)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct BlockedPageView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router

    var body: some View {
        Screen {
            Text("instagram.com").type(.caption, OL.muted)
                .frame(maxWidth: .infinity)
                .padding(12)
                .softCard(radius: 14)
            VStack(spacing: 12) {
                Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                    ForEach(0..<3) { row in
                        GridRow {
                            ForEach(0..<3) { column in
                                let index = row * 3 + column
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(index < 5 ? .white : index == 5 ? Color(hex: 0x9CBBA7) : OL.muted)
                                    .frame(width: 10, height: 10)
                            }
                        }
                    }
                }
                .frame(width: 84, height: 84)
                .background(OL.ink, in: Circle())
                Text("Not this week").type(.title)
                Text("You blocked instagram.com so week \(profile.snapshot.currentWeekNumber.grouped) could be yours.")
                    .type(.body, OL.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 90)
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter { PrimaryButton("Take me back") { router.back() } }
        }
    }
}

/// Shield, breathe, own it, choose, then either "you chose life" or a limit.
struct PauseFlowView: View {
    enum Step: String { case shield, breathe, own, choose, chose, limit }

    @Environment(Router.self) private var router
    #if DEBUG
    // Launch arg `-pauseStep shield|breathe|own|choose|chose|limit`. Debug builds only.
    @State private var step = UserDefaults.standard.string(forKey: "pauseStep").flatMap(Step.init) ?? .shield
    #else
    @State private var step = Step.shield
    #endif
    @State private var seconds = 7
    @State private var reason = 2
    @State private var choice = 0
    @State private var minutes = 5.0

    var body: some View {
        Group {
            switch step {
            case .shield: shield
            case .breathe: breathe
            case .own: own
            case .choose: choose
            case .chose: chose
            case .limit: limit
            }
        }
        .animation(.easeInOut, value: step)
    }

    private var shield: some View {
        Screen(spacing: 12, alignment: .center, scrolls: false) {
            Spacer()
            IconCircle(icon: "pause", diameter: 88, iconSize: 44, fill: OL.ink, color: .white)
            Color.clear.frame(height: 8)
            Text("Instagram is paused").type(.title)
            Text("You asked Onelife to step in. Take a moment before you open it.")
                .type(.body, OL.muted).multilineTextAlignment(.center)
            Spacer()
        } footer: {
            ButtonFooter {
                PrimaryButton("Take a moment") { step = .breathe }
                Button { router.back() } label: {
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
        Screen(photo: "BgPauses", spacing: 12, alignment: .center, scrolls: false) {
            Color.clear.frame(height: 24)
            Text("Breathe first").type(.title)
            Text("The app can wait ten seconds.").type(.body, OL.sub)
            Color.clear.frame(height: 56)
            BreathingRings(progress: Double(10 - seconds) / 10) { Text("\(seconds)").type(.hero) }
        } footer: {
            Button { router.back() } label: { Text("Close Instagram").type(.caption, OL.sub) }
                .buttonStyle(PressStyle())
                .padding(.vertical, 8)
        }
        .task {
            while seconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                seconds -= 1
            }
            step = .own
        }
    }

    private var own: some View {
        Screen(photo: "BgPauses", spacing: 12) {
            Text("Be honest. What is this for?").type(.title)
            Text("You have opened Instagram 4 times today.").type(.body, OL.sub)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("4th").type(.title)
                    Text("pause today").type(.caption, OL.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(Array([14, 22, 18, 30, 26, 38, 48].enumerated()), id: \.offset) { index, height in
                        RoundedRectangle(cornerRadius: 4).fill(index == 6 ? OL.coral : OL.line)
                            .frame(width: 11, height: CGFloat(height))
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(16)
            .card(border: true, shadow: 0.05)
            ForEach(Array([("msg", "Reply to someone"), ("book", "Look something up"),
                           ("clock", "I’m bored"), ("x", "Honestly, no reason")].enumerated()), id: \.offset) { index, item in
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
        } footer: {
            ButtonFooter { PrimaryButton("Continue") { step = .choose } }
        }
    }

    private var choose: some View {
        Screen(photo: "BgPauses", spacing: 12) {
            Text("Bored is a good moment").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Spend it on something you said you wanted.").type(.body, OL.sub)
            Color.clear.frame(height: 4)
            ForEach(Array([("msg", "Text Maya", "Friendships · 2 min"),
                           ("move", "Walk around the block", "Movement · 5 min"),
                           ("book", "Read one page", "Reading · 3 min")].enumerated()), id: \.offset) { index, item in
                let selected = choice == index
                Button { choice = index } label: {
                    HStack(spacing: 14) {
                        IconCircle(icon: item.0, diameter: 44, iconSize: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.1).type(.option)
                            Text(item.2).type(.caption, OL.muted)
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
        } footer: {
            ButtonFooter {
                PrimaryButton("Do this instead") { step = .chose }
                Button { step = .limit } label: { Text("I still want to open Instagram").type(.caption, OL.sub) }
                    .buttonStyle(PressStyle())
            }
        }
    }

    private var chose: some View {
        Screen(photo: "BgPauses", spacing: 12, alignment: .center, scrolls: false) {
            Spacer()
            Ring(progress: 0.82, diameter: 200) { Icon("check", 68) }
            Color.clear.frame(height: 16)
            Text("You chose your life").type(.title)
            Text("That was yours. Not the feed’s.").type(.body, OL.sub)
            Color.clear.frame(height: 8)
            HStack(spacing: 12) {
                stat("+12m", "taken back")
                stat("5", "good choices today")
            }
            Spacer()
        } footer: {
            ButtonFooter { PrimaryButton("Done") { router.back() } }
        }
    }

    private var limit: some View {
        Screen(photo: "BgPauses", spacing: 12) {
            Text("Your call. Set the limit.").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Onelife steps in again when time is up.").type(.body, OL.sub)
            VStack(spacing: 12) {
                Color.clear.frame(height: 40)
                Text("\(Int(minutes)) min").type(.hero)
                Text("on Instagram").type(.body, OL.sub)
                Color.clear.frame(height: 16)
                VStack(spacing: 10) {
                    OLSlider(value: $minutes, range: 1...20, trackHeight: 8, knob: 28, knobBorder: OL.ink,
                             label: "Minutes")
                    HStack {
                        Text("1 min").type(.caption, OL.muted)
                        Spacer()
                        Text("10 min").type(.caption, OL.muted)
                        Spacer()
                        Text("20 min").type(.caption, OL.muted)
                    }
                }
                .padding(16)
                .softCard(radius: 20)
                Color.clear.frame(height: 16)
                Text("Spend these minutes on purpose.").type(.caption, OL.sub)
            }
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter {
                PrimaryButton("Open for \(Int(minutes)) minutes") { router.back() }
                Button { router.back() } label: { Text("Never mind, close it").type(.caption, OL.sub) }
                    .buttonStyle(PressStyle())
            }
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
}

/// Three soft green circles around a progress ring.
struct BreathingRings<Center: View>: View {
    var progress: Double
    @ViewBuilder var center: Center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var inhale = false

    var body: some View {
        ZStack {
            Circle().fill(OL.green.opacity(0.05)).frame(width: 320, height: 320)
            Circle().fill(OL.green.opacity(0.08)).frame(width: 270, height: 270)
            Circle().fill(OL.green.opacity(0.1)).frame(width: 220, height: 220)
            Ring(progress: progress, diameter: 200) { center }
        }
        .scaleEffect(inhale ? 1.04 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { inhale = true }
        }
    }
}
