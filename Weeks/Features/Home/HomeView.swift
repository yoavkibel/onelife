import SwiftUI
import SwiftData

struct HomeView: View {
    let profile: UserProfile
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    private enum Mode { case remaining, spent }

    @State private var now = Date()
    @State private var mode: Mode = .remaining
    @State private var recolor = 0.0

    private var snapshot: LifeSnapshot {
        LifeMath.snapshot(birthdate: profile.birthdate, lifespanYears: profile.lifespanYears, now: now)
    }
    private var segments: [GridSegment] {
        TimeAllocation.segments(hours: profile.dailyHours, futureWeeks: snapshot.weeksLeft)
    }

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    header
                    modeToggle
                    LifeGrid(snapshot: snapshot, segments: segments, recolorProgress: recolor)
                    legend
                    if !profile.wantMore.isEmpty {
                        Text("More of: " + profile.wantMore.joined(separator: ", ") + ".")
                            .font(Typography.body)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.top, Spacing.s)
                    }
                    // TODO(pauser): app pauser entry point goes here.
                    // TODO(goals): goal tracking summary goes here.
                    #if DEBUG
                    Button("Reset onboarding (debug)") { reset() }
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textTertiary)
                        .padding(.top, Spacing.l)
                    #endif
                }
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.l)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = Date() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Week \(snapshot.currentWeekNumber.grouped)")
                .font(Typography.hero)
                .foregroundStyle(Palette.text)
            Text("\(snapshot.weeksLeft.grouped) weeks left")
                .font(Typography.headline)
                .foregroundStyle(Palette.amber)
        }
    }

    private var modeToggle: some View {
        HStack(spacing: Spacing.l) {
            toggleItem("Lived / Remaining", active: mode == .remaining) { set(.remaining, to: 0) }
            toggleItem("How it's spent", active: mode == .spent) { set(.spent, to: 1) }
        }
        .padding(.top, Spacing.s)
    }

    private func toggleItem(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(title)
                    .font(Typography.caption)
                    .foregroundStyle(active ? Palette.text : Palette.textTertiary)
                Rectangle().fill(active ? Palette.text : .clear).frame(height: 1)
            }
            .fixedSize()
            .frame(minHeight: 44, alignment: .top)
            .contentShape(Rectangle())
        }
    }

    private func set(_ new: Mode, to value: Double) {
        guard mode != new else { return }
        Haptics.soft()
        mode = new
        withAnimation(.easeInOut(duration: 1.6)) { recolor = value }
    }

    @ViewBuilder
    private var legend: some View {
        if mode == .spent {
            VStack(alignment: .leading, spacing: Spacing.s) {
                ForEach(segments) { s in
                    HStack {
                        RoundedRectangle(cornerRadius: 1.5).fill(Palette.fill(for: s.category)).frame(width: 9, height: 9)
                        Text(s.category.label).font(Typography.caption).foregroundStyle(Palette.textSecondary)
                        Spacer()
                        Text("\(s.weeks.grouped) weeks")
                            .font(Typography.caption).monospacedDigit()
                            .foregroundStyle(s.category == .free ? Palette.amber : Palette.textSecondary)
                    }
                }
            }
            .padding(.top, Spacing.s)
            .transition(.opacity)
        } else {
            HStack(spacing: Spacing.l) {
                swatch(Palette.lived, "Lived")
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 1.5).stroke(Palette.remainingOutline, lineWidth: 1).frame(width: 9, height: 9)
                    Text("Remaining").font(Typography.caption).foregroundStyle(Palette.textSecondary)
                }
                swatch(Palette.amber, "This week")
            }
            .padding(.top, Spacing.xs)
            .transition(.opacity)
        }
    }

    private func swatch(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: 9, height: 9)
            Text(title).font(Typography.caption).foregroundStyle(Palette.textSecondary)
        }
    }

    #if DEBUG
    private func reset() {
        try? context.delete(model: UserProfile.self)
        try? context.delete(model: UserSettings.self)
        try? context.save()
    }
    #endif
}
