import SwiftUI
import SwiftData

/// Figma has no screens for these three, so they are built from the same parts.
enum PauseSheet: String, Identifiable {
    case chooseApps, windDown, setup
    var id: String { rawValue }
}

struct ChooseAppsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \PauseRule.createdAt) private var rules: [PauseRule]
    @State private var input = ""

    var body: some View {
        Screen(photo: "BgPauses") {
            TitleBar(title: "Choose apps", icon: "close", trailing: false) { dismiss() }
            Text("Which apps pull you in?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            TextField("App name", text: $input)
                .font(.system(size: TextStyle.option.size, weight: .semibold))
                .foregroundStyle(OL.ink)
                .tint(OL.green)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(addTyped)
                .padding(18)
                .softCard()
            FlowLayout(spacing: 8) {
                ForEach(PauseApps.suggestions.filter { PauseApps.rule(named: $0, in: rules) == nil }, id: \.self) { name in
                    Button { PauseApps.add(name, to: context) } label: {
                        Text("+ \(name)").type(.caption)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .softCard(radius: 19)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            if !rules.isEmpty {
                Text("On your list").type(.h2).padding(.top, 10)
                ForEach(rules) { rule in
                    PauseRow(title: rule.name, detail: "Added") {
                        LetterTile(letter: String(rule.name.prefix(1)).uppercased())
                    } trailing: {
                        Button { remove(rule) } label: {
                            IconCircle(icon: "close", diameter: 36, iconSize: 14, fill: OL.card)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Remove \(rule.name)")
                    }
                }
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("Done") {
                    addTyped()
                    dismiss()
                }
            }
        }
    }

    private func addTyped() {
        PauseApps.add(input, to: context)
        input = ""
    }

    private func remove(_ rule: PauseRule) {
        PauseAllowances().revoke(rule.name)
        context.delete(rule)
        try? context.save()
    }
}

struct WindDownSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WindDown.startKey) private var start = WindDown.defaultStart
    @AppStorage(WindDown.endKey) private var end = WindDown.defaultEnd

    var body: some View {
        Screen(photo: "BgPauses") {
            TitleBar(title: "Wind down", icon: "close", trailing: false) { dismiss() }
            Text("When is it quiet?").type(.title)
            Text("During these hours the pause doesn’t offer to open the app.").type(.body, OL.sub)
            time("From", $start)
            time("Until", $end)
        } footer: {
            ButtonFooter { PrimaryButton("Done") { dismiss() } }
        }
    }

    private func time(_ title: String, _ minutes: Binding<Int>) -> some View {
        let date = Binding<Date> {
            Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60,
                                  second: 0, of: Date()) ?? Date()
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        return DatePicker(selection: date, displayedComponents: .hourAndMinute) {
            Text(title).type(.option)
        }
        .tint(OL.green)
        .padding(14)
        .softCard()
    }
}

struct PauseSetupSheet: View {
    /// The app "Try the pause" runs on, if any is switched on.
    let tryApp: String?
    let tryPause: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var steps: [(String, String)] {
        [("Open Shortcuts", "Go to Automation and tap +."),
         ("Choose App", "Pick the app, keep “Is Opened”, and choose Run Immediately."),
         ("Add the action", "New Blank Automation, then search for “Pause before an app”."),
         ("Name the app", "Choose the same app from your list. Repeat for each one.")]
    }

    private var opening: String {
        if #available(iOS 26.0, *) { return "iPhone may ask before it opens Onelife." }
        return "On this iOS version, iPhone asks you to tap before it opens Onelife."
    }

    var body: some View {
        Screen(photo: "BgPauses", spacing: 10) {
            TitleBar(title: "Setting up", icon: "close", trailing: false) { dismiss() }
            Text("How to set this up").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Onelife can’t see or block other apps. A pause starts only through an automation you add in Shortcuts.")
                .type(.body, OL.sub)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: 12) {
                    LetterTile(letter: "\(index + 1)")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.0).type(.option)
                        Text(step.1).type(.caption, OL.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .card(radius: 18)
            }
            Text(opening).type(.caption, OL.sub)
            Button {
                if let url = URL(string: "shortcuts://") { openURL(url) }
            } label: {
                Text("Open Shortcuts").type(.option)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .softCard()
            }
            .buttonStyle(PressStyle())
        } footer: {
            ButtonFooter {
                if let tryApp {
                    PrimaryButton("Try the pause") {
                        dismiss()
                        tryPause(tryApp)
                    }
                } else {
                    Text("Add an app and switch it on to try the pause.").type(.caption, OL.sub)
                }
            }
        }
    }
}
