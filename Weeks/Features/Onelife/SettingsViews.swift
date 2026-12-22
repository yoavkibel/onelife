import SwiftUI
import SwiftData

struct SettingsTabView: View {
    private enum Editor: String, Identifiable {
        case birthday, lifespan, wantMore, wake
        var id: String { rawValue }
    }

    let profile: UserProfile
    @Environment(Router.self) private var router
    @Query private var settings: [UserSettings]
    @AppStorage("mathDifficulty") private var difficulty = "medium"
    @AppStorage("showWeeksLeft") private var showWeeksLeft = true
    @AppStorage("weeklyReviewReminder") private var weeklyReminder = true
    @AppStorage("hapticsEnabled") private var haptics = true
    @State private var editor: Editor?

    var body: some View {
        let wake = settings.first?.wakeMinutes ?? 7 * 60
        Screen(photo: "BgToday", spacing: 8) {
            Text("Settings").type(.title)
            Text("Your life").type(.caption, OL.sub)
            group {
                row("Birthday", profile.birthdate.formatted(.dateTime.day().month(.abbreviated).year())) { editor = .birthday }
                divider
                row("Plan to live to", "\(profile.lifespanYears)") { editor = .lifespan }
                divider
                row("My typical day", "\(profile.plan.base.weekday.hours(for: .work).formatted())h work") { router.push(.typicalDay) }
                divider
                row("More of", "\(profile.wantMore.count) chosen") { editor = .wantMore }
            }
            Text("Mornings").type(.caption, OL.sub)
            group {
                row("Wake time", String(format: "%d:%02d", wake / 60, wake % 60)) { editor = .wake }
                divider
                row("Challenge", (settings.first?.challenge ?? .mathSprint).title) { router.push(.chooseChallenge) }
                divider
                Menu {
                    Picker("Difficulty", selection: $difficulty) {
                        ForEach(["easy", "medium", "hard"], id: \.self) { Text($0.capitalized).tag($0) }
                    }
                } label: {
                    rowLabel("Difficulty", difficulty.capitalized)
                }
                .buttonStyle(PressStyle())
            }
            Text("Gentleness").type(.caption, OL.sub)
            group {
                toggle("Show weeks left", $showWeeksLeft)
                divider
                toggle("Weekly review reminder", $weeklyReminder)
                divider
                toggle("Haptics", $haptics)
            }
        } footer: {
            TabBar()
        }
        .sheet(item: $editor) { ProfileEditor(profile: profile, field: $0.rawValue) }
    }

    private var divider: some View { Rectangle().fill(OL.line).frame(height: 1) }

    private func group(@ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            .softCard()
    }

    private func row(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowLabel(title, value) }.buttonStyle(PressStyle())
    }

    private func rowLabel(_ title: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(title).type(.body).frame(maxWidth: .infinity, alignment: .leading)
            Text(value).type(.body, OL.muted)
            Icon("right", 16, OL.muted)
        }
        .frame(height: 46)
    }

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(title).type(.body).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(SwitchStyle())
            .frame(height: 46)
    }
}

/// Figma has no screen for editing these, so they use system controls in a sheet.
private struct ProfileEditor: View {
    let profile: UserProfile
    let field: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var birthdate = Date()
    @State private var lifespan = 90
    @State private var wantMore: Set<String> = []
    @State private var wake = Date()
    @Query private var settings: [UserSettings]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch field {
            case "birthday":
                Text("Birthday").type(.h2)
                DatePicker("Birthday", selection: $birthdate, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
            case "lifespan":
                Text("Plan to live to").type(.h2)
                Picker("Age", selection: $lifespan) {
                    ForEach(50...120, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.wheel)
            case "wake":
                Text("Wake time").type(.h2)
                DatePicker("Wake time", selection: $wake, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
            default:
                Text("More of").type(.h2)
                Chips(options: WantMore.options, selection: $wantMore)
            }
            Spacer(minLength: 0)
            PrimaryButton("Save", action: save)
        }
        .padding(24)
        .presentationDetents([.medium])
        .presentationBackground(.white)
        .onAppear {
            birthdate = profile.birthdate
            lifespan = profile.lifespanYears
            wantMore = Set(profile.wantMore)
            let minutes = settings.first?.wakeMinutes ?? 7 * 60
            wake = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        }
    }

    private func save() {
        switch field {
        case "birthday": profile.birthdate = birthdate
        case "lifespan": profile.lifespanYears = lifespan
        case "wake":
            let time = Calendar.current.dateComponents([.hour, .minute], from: wake)
            let minutes = (time.hour ?? 7) * 60 + (time.minute ?? 0)
            if let existing = settings.first {
                existing.wakeMinutes = minutes
            } else {
                context.insert(UserSettings(wakeMinutes: minutes))
            }
        default:
            let offered = WantMore.options
            profile.wantMore = offered.filter(wantMore.contains) + wantMore.subtracting(offered).sorted()
        }
        try? context.save() // Autosave retries; the change is already in the context.
        dismiss()
    }
}

struct TypicalDayView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @State private var draft: ProfileDraft
    @State private var weekend = false
    @State private var saveFailed = false

    init(profile: UserProfile) {
        self.profile = profile
        _draft = State(initialValue: ProfileDraft(profile: profile))
    }

    private var day: DailyHours { weekend ? draft.weekend : draft.weekday }

    var body: some View {
        let snapshot = profile.snapshot
        let free = TimeAllocation.segments(plan: draft.plan, snapshot: snapshot).freeWeeks
        Screen(photo: "BgToday", spacing: 12) {
            TitleBar(title: "My typical day") { router.back() }
            Segments(options: [(false, "Weekdays"), (true, "Weekends")], selection: $weekend)
            ForEach(LifeCategory.editable) { category in
                VStack(spacing: 6) {
                    HStack {
                        Text(category == .work ? "Work" : category.label).type(.caption)
                        Spacer()
                        Text(duration(day.hours(for: category))).type(.caption, OL.sub)
                    }
                    OLSlider(value: binding(category), range: 0...12, step: 0.5, color: color(category),
                             label: category.label)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(free.grouped) free weeks").type(.h2, OL.green)
                Text("\(duration(draft.plan.base.average.freePerDay)) a day is yours").type(.caption, OL.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(fill: OL.greenTint)
        } footer: {
            ButtonFooter { PrimaryButton("Update my weeks", action: save) }
        }
        .alert("Couldn't save your changes.", isPresented: $saveFailed) {}
    }

    private func binding(_ category: LifeCategory) -> Binding<Double> {
        Binding {
            day.hours(for: category)
        } set: { value in
            if weekend {
                // Touching a weekend slider makes weekends their own day.
                draft.weekendDiffers = true
                draft.weekend.adjust(category, by: value - draft.weekend.hours(for: category))
            } else {
                draft.weekday.adjust(category, by: value - draft.weekday.hours(for: category))
                if !draft.weekendDiffers { draft.weekend = draft.weekday }
            }
        }
    }

    private func color(_ category: LifeCategory) -> Color {
        switch category {
        case .sleep, .work: OL.ink
        case .phone: OL.coral
        default: Color(hex: 0x9CBBA7)
        }
    }

    private func duration(_ hours: Double) -> String {
        let minutes = Int((hours * 60).rounded())
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }

    private func save() {
        draft.apply(to: profile)
        do {
            try context.save()
            router.back()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
