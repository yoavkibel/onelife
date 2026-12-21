import SwiftUI
import SwiftData

struct SettingsView: View {
    let profile: UserProfile
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProfileDraft
    @State private var saveFailed = false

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

                    Text("More of").labelStyle().padding(.top, Spacing.m)
                    WantMoreChips(selection: $draft.wantMore)
                }
                .font(Typography.body)
                .foregroundStyle(Palette.text)
                .tint(Palette.amber)
                .padding(Spacing.l)
            }
            .background(Palette.background)
            .navigationTitle("Your life")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .tint(Palette.text)
            .alert("Couldn't save your changes.", isPresented: $saveFailed) {}
        }
    }

    private func save() {
        draft.apply(to: profile)
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
