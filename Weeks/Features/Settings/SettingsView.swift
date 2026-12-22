import SwiftUI
import SwiftData

struct SettingsView: View {
    let profile: UserProfile
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProfileDraft
    @State private var saveFailed = false
    @Query private var settings: [UserSettings]
    @AppStorage("morningGateEnabled") private var gateEnabled = false
    @State private var gateOn = false
    @State private var wake = Date()
    @State private var challenge = ChallengeKind.mathSprint
    #if DEBUG
    // Launch arg `-openSheet blocking` (see HomeView). Debug builds only.
    @State private var showBlocking = UserDefaults.standard.string(forKey: "openSheet") == "blocking"
    #endif

    init(profile: UserProfile) {
        self.profile = profile
        _draft = State(initialValue: ProfileDraft(profile: profile))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    DatePicker("Born", selection: $draft.birthdate, in: ...Date(), displayedComponents: .date)
                    Stepper("Expect to live to \(draft.lifespanYears)", value: $draft.lifespanYears, in: 50...120)

                    Text(draft.weekendDiffers ? "Weekdays" : "A typical day").labelStyle().padding(.top, Spacing.m)
                    HourRows(hours: $draft.weekday)

                    Toggle("Weekends are different", isOn: $draft.weekendDiffers)
                        .padding(.top, Spacing.s)
                    if draft.weekendDiffers {
                        Text("Weekends").labelStyle()
                        HourRows(hours: $draft.weekend)
                    }

                    Toggle("I plan to retire", isOn: $draft.retires)
                        .padding(.top, Spacing.m)
                    if draft.retires {
                        Stepper("Retire at \(draft.retirementAge)", value: $draft.retirementAge, in: 30...100)
                    }

                    Text("Morning gate").labelStyle().padding(.top, Spacing.m)
                    Toggle("Do a challenge to start the day", isOn: $gateOn)
                    if gateOn {
                        DatePicker("From", selection: $wake, displayedComponents: .hourAndMinute)
                        Picker("Challenge", selection: $challenge) {
                            ForEach(ChallengeKind.available) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Text("This locks Weeks only. Other apps still open.")
                            .font(Typography.caption)
                            .foregroundStyle(Palette.textSecondary)
                    }

                    NavigationLink {
                        BlockedSitesView()
                    } label: {
                        HStack {
                            Text("Blocked websites")
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(Palette.textTertiary)
                        }
                        .frame(minHeight: 44)
                    }
                    .padding(.top, Spacing.s)

                    Text("More of").labelStyle().padding(.top, Spacing.m)
                    WantMoreChips(selection: $draft.wantMore)
                }
                .font(Typography.body)
                .foregroundStyle(Palette.text)
                .tint(Palette.amber)
                .padding(Spacing.l)
            }
            .background(Palette.background)
            #if DEBUG
            .navigationDestination(isPresented: $showBlocking) { BlockedSitesView() }
            #endif
            .navigationTitle("Your life")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .tint(Palette.text)
            .alert("Couldn't save your changes.", isPresented: $saveFailed) {}
            .onAppear {
                let minutes = settings.first?.wakeMinutes ?? 7 * 60
                gateOn = gateEnabled
                wake = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
                challenge = settings.first?.challenge ?? .mathSprint
            }
        }
    }

    private func save() {
        draft.apply(to: profile)
        let time = Calendar.current.dateComponents([.hour, .minute], from: wake)
        let minutes = (time.hour ?? 7) * 60 + (time.minute ?? 0)
        if let existing = settings.first {
            existing.wakeMinutes = minutes
            existing.challenge = challenge
        } else {
            context.insert(UserSettings(wakeMinutes: minutes, challenge: challenge))
        }
        do {
            try context.save()
            gateEnabled = gateOn
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
