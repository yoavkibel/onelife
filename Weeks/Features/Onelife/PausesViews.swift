import SwiftUI
import SwiftData

// Website blocking and the morning gate switch are real. Apps can't be limited without Family
// Controls, so a pause starts from a Shortcuts automation that runs `PauseBeforeAppIntent`.

struct PausesView: View {
    private enum Tab { case apps, websites }

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    #if DEBUG
    // Launch arg `-segment websites`. Debug builds only.
    @State private var tab: Tab = UserDefaults.standard.string(forKey: "segment") == "websites" ? .websites : .apps
    #else
    @State private var tab = Tab.apps
    #endif
    @State private var sheet: PauseSheet?
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @AppStorage(WindDown.enabledKey) private var windDown = true
    @AppStorage(WindDown.startKey) private var windDownStart = WindDown.defaultStart
    @AppStorage(WindDown.endKey) private var windDownEnd = WindDown.defaultEnd
    @AppStorage(PauseRequest.stampKey) private var requestStamp = 0.0
    @Query private var settings: [UserSettings]
    @Query(sort: \PauseRule.createdAt) private var rules: [PauseRule]
    @Query private var events: [PauseEvent]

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
        // A pause asked for from Shortcuts must not end up behind a sheet.
        .onChange(of: requestStamp) { sheet = nil }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .chooseApps: ChooseAppsSheet()
            case .windDown: WindDownSheet()
            case .setup:
                PauseSetupSheet(tryApp: rules.first(where: \.isEnabled)?.name) { router.push(.pauseFlow($0)) }
            }
        }
    }

    @ViewBuilder
    private var apps: some View {
        if rules.isEmpty {
            Text("No apps yet. Choose the ones that pull you in.").type(.body, OL.muted)
                .padding(.vertical, 6)
        }
        ForEach(rules) { rule in
            PauseRow(title: rule.name, detail: detail(rule),
                     isOn: Binding(get: { rule.isEnabled }, set: { rule.isEnabled = $0; try? context.save() })) {
                LetterTile(letter: String(rule.name.prefix(1)).uppercased())
            } open: {
                router.push(.editLimit(rule.name))
            }
        }
        Button { sheet = .chooseApps } label: {
            Text("+  Choose apps").type(.option)
                .frame(maxWidth: .infinity)
                .padding(14)
                .softCard()
        }
        .buttonStyle(PressStyle())
        PauseRow(title: "How to set this up", detail: "Pauses start from a Shortcuts automation", grey: true,
                 open: { sheet = .setup }) {
            IconCircle(icon: "spark")
        } trailing: {
            Icon("right", 16, OL.muted)
        }
        Text("Protected times").type(.h2).padding(.top, 10)
        PauseRow(title: "Morning gate", detail: "Challenge first · \(WindDown.clock(settings.first?.wakeMinutes ?? 7 * 60))",
                 grey: true, isOn: gate) {
            IconCircle(icon: "sun")
        } open: {
            router.push(.chooseChallenge)
        }
        PauseRow(title: "Wind down",
                 detail: "Quiet from \(WindDown.clock(windDownStart)) to \(WindDown.clock(windDownEnd))",
                 grey: true, isOn: $windDown) {
            IconCircle(icon: "moon")
        } open: {
            sheet = .windDown
        }
    }

    /// The skip is recorded before the switch flips: once it has, a locked gate replaces this screen.
    private var gate: Binding<Bool> {
        Binding(get: { gateEnabled }, set: { on in
            if on {
                GateGrace.skipTodayIfLocked(context: context, wakeMinutes: settings.first?.wakeMinutes ?? 7 * 60,
                                            challenge: settings.first?.challenge ?? .mathSprint)
                try? context.save() // Autosave retries; the change is already in the context.
            }
            gateEnabled = on
            Reminders.refresh(context: context)
        })
    }

    private func detail(_ rule: PauseRule) -> String {
        guard rule.isEnabled else { return "Not paused · switched off" }
        // Nothing is paused until a Shortcuts automation has sent this app here at least once.
        guard events.contains(where: { $0.appName == rule.name }) else { return "Set up in Shortcuts to pause" }
        return "Pause first · " + (rule.dailyLimitMinutes == 0 ? "no limit" : "\(rule.dailyLimitMinutes) min a day")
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
            if list.domains.isEmpty {
                Text("No sites yet.").type(.caption, OL.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(list.domains, id: \.self) { domain in
                PauseRow(title: domain, detail: Blocklist.status(enabled: enabled, authorized: authorized,
                                                                  mode: mode, gateEnabled: gateEnabled),
                         open: { router.push(.blockedPage(domain)) }) {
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
    /// Not written until the site is added: the mode applies to every site.
    @State private var picked: Blocklist.Mode?

    var body: some View {
        Screen(photo: "BgNightstand") {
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
            choice("Always", "Applies to every site on your list", .always)
            choice("Until your morning challenge", "Applies to every site on your list", .untilChallenge)
        } footer: {
            ButtonFooter { PrimaryButton("Block this site", action: add) }
        }
    }

    private func choice(_ title: String, _ detail: String, _ value: Blocklist.Mode) -> some View {
        let selected = (picked ?? mode) == value
        return Button { picked = value } label: {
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
        if let picked { mode = picked }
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
    /// The app being edited. Empty takes it from the route.
    var name = ""

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var rules: [PauseRule]
    @State private var loaded = ""
    @State private var minutes = 0.0
    @State private var delay = 6
    @State private var askToOwnIt = true

    private var app: String {
        if !name.isEmpty { return name }
        if !loaded.isEmpty { return loaded }
        if case .editLimit(let routed) = router.path.last { return routed }
        return ""
    }

    var body: some View {
        Screen(photo: "BgNightstand", spacing: 16) {
            TitleBar(title: app) { router.back() }
            Text("How much is enough?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            VStack(spacing: 18) {
                Text(minutes == 0 ? "Off" : "\(Int(minutes))m").type(.hero)
                Text(minutes == 0 ? "no daily limit" : "a day").type(.caption, OL.muted)
                OLSlider(value: $minutes, range: 0...120, step: 5, knob: 28, label: "Minutes a day")
                    .frame(maxWidth: 300)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .softCard(radius: 22)
            Text("Pause before it opens").type(.option)
            Segments(options: [(3, "3 sec"), (6, "6 sec"), (10, "10 sec")], selection: $delay, height: 37)
            Text("When the time is used up").type(.option)
            option("Ask me to own it", "Write one line, then 5 more minutes", selected: askToOwnIt) { askToOwnIt = true }
            option("Close it for today", "The pause won’t offer it until tomorrow", selected: !askToOwnIt) { askToOwnIt = false }
            Button(action: remove) {
                Text("Remove from list").type(.caption, OL.coral)
                    .frame(maxWidth: .infinity)
                    .padding(8)
            }
            .buttonStyle(PressStyle())
        } footer: {
            ButtonFooter { PrimaryButton("Save limit", action: save) }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard loaded.isEmpty, let rule = PauseApps.rule(named: app, in: rules) else { return }
        loaded = rule.name
        minutes = Double(rule.dailyLimitMinutes)
        delay = rule.delaySeconds
        askToOwnIt = rule.askToOwnIt
    }

    private func save() {
        if let rule = PauseApps.rule(named: app, in: rules) {
            rule.dailyLimitMinutes = Int(minutes)
            rule.delaySeconds = delay
            rule.askToOwnIt = askToOwnIt
            try? context.save()
        }
        router.back()
    }

    private func remove() {
        if let rule = PauseApps.rule(named: app, in: rules) {
            PauseAllowances().revoke(rule.name)
            context.delete(rule)
            try? context.save()
        }
        router.back()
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

/// What a listed site's row leads to. Safari shows Screen Time's own page, not this one.
struct BlockedPageView: View {
    let profile: UserProfile
    /// Empty takes it from the route.
    var domain = ""

    @Environment(Router.self) private var router
    @AppStorage(Blocklist.enabledKey) private var enabled = false
    @AppStorage(Blocklist.modeKey) private var mode = Blocklist.Mode.untilChallenge
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @State private var routed = ""

    private var site: String {
        if !domain.isEmpty { return domain }
        if !routed.isEmpty { return routed }
        if case .blockedPage(let name) = router.path.last { return name }
        return "This site"
    }

    /// Never says blocked when it isn't. The gate is open while this screen is on show.
    private var message: String {
        let status = Blocklist.status(enabled: enabled, authorized: WebBlocker.isAuthorized,
                                      mode: mode, gateEnabled: gateEnabled)
        if status.hasPrefix("Not blocked") {
            return "\(site) is on your list, but it isn’t blocked right now."
        }
        if mode == .untilChallenge {
            return "\(site) is blocked each morning until your challenge is done."
        }
        return "You blocked \(site) so week \(profile.snapshot.currentWeekNumber.grouped) could be yours."
    }

    private var blocked: Bool {
        !Blocklist.status(enabled: enabled, authorized: WebBlocker.isAuthorized,
                          mode: mode, gateEnabled: gateEnabled).hasPrefix("Not blocked")
    }

    var body: some View {
        Screen {
            Text(site).type(.caption, OL.muted)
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
                Text(blocked ? "Not this week" : "Not blocked yet").type(.title)
                Text(message)
                    .type(.body, OL.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 90)
            .frame(maxWidth: .infinity)
        } footer: {
            ButtonFooter { PrimaryButton("Take me back") { router.back() } }
        }
        .onAppear { routed = site }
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
