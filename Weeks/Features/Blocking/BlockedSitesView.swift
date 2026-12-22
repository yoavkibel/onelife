import SwiftUI

/// Changes here take effect immediately, unlike the rest of settings.
struct BlockedSitesView: View {
    @AppStorage(Blocklist.storageKey) private var stored = ""
    @AppStorage(Blocklist.enabledKey) private var enabled = false
    @AppStorage(Blocklist.modeKey) private var mode = Blocklist.Mode.untilChallenge
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @State private var input = ""
    @State private var invalid = false
    @State private var authorized = WebBlocker.isAuthorized
    @State private var accessFailed = false

    private var list: Blocklist { Blocklist(stored: stored) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Toggle("Block these sites", isOn: $enabled)

                if enabled {
                    Picker("When", selection: $mode) {
                        ForEach(Blocklist.Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if mode == .untilChallenge {
                        note(gateEnabled
                             ? "The block starts when you open Weeks after your wake time, and lifts when you finish."
                             : "Turn on the morning gate in settings, or choose Always.")
                    }
                }

                if !authorized {
                    note("Nothing is blocked until you allow Screen Time access.")
                    PrimaryButton(title: "Allow Screen Time access") { requestAccess() }
                }

                Text("Websites").labelStyle().padding(.top, Spacing.m)
                ForEach(list.domains, id: \.self) { domain in
                    HStack {
                        Text(domain)
                        Spacer()
                        StepButton(systemName: "xmark") { edit { $0.remove(domain) } }
                            .accessibilityLabel("Remove \(domain)")
                    }
                }

                TextField("Add a website", text: $input)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addTyped)
                    .padding(Spacing.m)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.hairline))
                if invalid {
                    note("Enter an address like example.com. The list holds \(Blocklist.limit).")
                }

                FlowLayout(spacing: 10) {
                    ForEach(Blocklist.suggestions.filter { !list.domains.contains($0) }, id: \.self) { domain in
                        Button("+ \(domain)") {
                            Haptics.soft()
                            edit { $0.add(domain) }
                        }
                        .font(Typography.caption)
                        .foregroundStyle(Palette.text)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .overlay(Capsule().stroke(Palette.hairline))
                    }
                }
            }
            .font(Typography.body)
            .foregroundStyle(Palette.text)
            .tint(Palette.amber)
            .padding(Spacing.l)
        }
        .background(Palette.background)
        .navigationTitle("Blocked websites")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Screen Time access isn't available.", isPresented: $accessFailed) {} message: {
            Text("It may have been declined, or this build lacks the Family Controls capability.")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(Typography.caption).foregroundStyle(Palette.textSecondary)
    }

    private func edit(_ change: (inout Blocklist) -> Void) {
        var copy = list
        change(&copy)
        stored = copy.stored
    }

    private func addTyped() {
        var copy = list
        invalid = !copy.add(input)
        if !invalid {
            stored = copy.stored
            input = ""
        }
    }

    private func requestAccess() {
        Task {
            do { try await WebBlocker.requestAccess() } catch { accessFailed = true }
            authorized = WebBlocker.isAuthorized
            // While this screen is open the gate is not locked, so only "Always" applies now.
            WebBlocker.apply(list.active(enabled: enabled, mode: mode, gateLocked: false))
        }
    }
}
