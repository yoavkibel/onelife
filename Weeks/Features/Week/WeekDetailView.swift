import SwiftUI
import SwiftData

/// One week of the grid: its dates, the age you were or will be, and a note.
struct WeekDetailView: View {
    let birthdate: Date
    let totalWeeks: Int
    @State var index: Int

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var entries: [WeekEntry]
    @State private var note = ""
    @State private var saveFailed = false

    private var range: DateInterval { LifeMath.dateRange(week: index, birthdate: birthdate) }

    private var entry: WeekEntry? {
        entries.first { LifeMath.weekIndex(dayKey: $0.startDay, birthdate: birthdate) == index }
    }

    private var age: Int {
        Calendar.current.dateComponents([.year], from: Calendar.current.startOfDay(for: birthdate), to: range.start).year ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                StepButton(systemName: "chevron.left", isEnabled: index > 0) { move(-1) }
                    .accessibilityLabel("Previous week")
                Spacer()
                Text("Week \((index + 1).grouped)").font(Typography.title)
                Spacer()
                StepButton(systemName: "chevron.right", isEnabled: index < totalWeeks - 1) { move(1) }
                    .accessibilityLabel("Next week")
            }
            // The interval's end is the next week's first day, so show the day before it.
            Text("\(range.start.formatted(date: .abbreviated, time: .omitted)) to \(range.end.addingTimeInterval(-43_200).formatted(date: .abbreviated, time: .omitted)) · age \(age)")
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity)

            TextField("What was this one for?", text: $note, axis: .vertical)
                .font(Typography.body)
                .lineLimit(3...8)
                .padding(Spacing.m)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.hairline))

            Spacer(minLength: 0)
            PrimaryButton(title: "Done") {
                if store() { dismiss() }
            }
        }
        .foregroundStyle(Palette.text)
        .tint(Palette.amber)
        .padding(Spacing.l)
        .presentationDetents([.medium])
        .presentationBackground(Palette.background)
        .onAppear { note = entry?.note ?? "" }
        // Also covers swiping the sheet away.
        .onDisappear { _ = store() }
        .alert("Couldn't save your note.", isPresented: $saveFailed) {}
    }

    private func move(_ delta: Int) {
        guard store() else { return }
        index += delta
        note = entry?.note ?? ""
    }

    /// Writes the note for the week on screen. An emptied note removes the entry.
    private func store() -> Bool {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let entry {
            if text.isEmpty { context.delete(entry) }
            else if entry.note != text { entry.note = text }
        } else if !text.isEmpty {
            context.insert(WeekEntry(startDay: LifeMath.dayKey(range.start), note: text))
        }
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            saveFailed = true
            return false
        }
    }
}
