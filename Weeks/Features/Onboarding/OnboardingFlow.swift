import SwiftUI
import SwiftData

struct OnboardingFlow: View {
    @Environment(\.modelContext) private var context
    @State private var vm = OnboardingViewModel()

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ZStack {
                    switch vm.step {
                    case .birth: BirthStep(vm: vm).transition(.opacity)
                    case .day: DayStep(vm: vm).transition(.opacity)
                    case .reveal: RevealStep(vm: vm).transition(.opacity)
                    case .wantMore: WantMoreStep(vm: vm) { vm.finish(in: context) }.transition(.opacity)
                    }
                }
                .animation(Motion.slow, value: vm.step)
            }
        }
    }

    private var topBar: some View {
        HStack {
            if vm.canGoBack {
                BackButton { withAnimation(Motion.slow) { vm.back() } }
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer()
            Text("\(vm.step.rawValue + 1) / \(OnboardingViewModel.Step.allCases.count)")
                .labelStyle()
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, Spacing.s)
    }
}

// MARK: - Step 1: birthdate + lifespan, grid forms

private struct BirthStep: View {
    @Bindable var vm: OnboardingViewModel
    @State private var form = 0.0
    @State private var pulse = false

    var body: some View {
        VStack(spacing: Spacing.m) {
            Text("When were you born?")
                .font(Typography.title)
                .foregroundStyle(Palette.text)
                .padding(.top, Spacing.s)

            LifeGrid(snapshot: vm.snapshot, formProgress: form, showsPulse: pulse)
                .frame(maxHeight: 290)

            HStack(spacing: Spacing.xs) {
                Text("\(vm.snapshot.livedCells.grouped) lived")
                    .foregroundStyle(Palette.textSecondary)
                Text("·").foregroundStyle(Palette.textTertiary)
                Text("\(vm.snapshot.weeksLeft.grouped) left")
                    .foregroundStyle(Palette.amber)
            }
            .font(Typography.caption)
            .monospacedDigit()

            DatePicker("Birthdate", selection: $vm.birthdate,
                       in: Date.distantPast...Date(), displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .colorScheme(.dark)
                .frame(height: 120)
                .clipped()

            HStack {
                Text("Expect to live to").font(Typography.body).foregroundStyle(Palette.textSecondary)
                Spacer()
                StepButton(systemName: "minus", isEnabled: vm.lifespanYears > 50) { vm.adjustLifespan(by: -1) }
                Text("\(vm.lifespanYears)")
                    .font(Typography.number)
                    .foregroundStyle(Palette.text)
                    .frame(minWidth: 60)
                StepButton(systemName: "plus", isEnabled: vm.lifespanYears < 120) { vm.adjustLifespan(by: 1) }
            }

            Spacer(minLength: 0)
            PrimaryButton(title: "Continue") { withAnimation(Motion.slow) { vm.next() } }
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
        .task {
            form = 0; pulse = false
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(Motion.grid) { form = 1 }
            try? await Task.sleep(for: .milliseconds(3000))
            withAnimation(Motion.fade) { pulse = true }
        }
    }
}

// MARK: - Step 2: typical day

private struct DayStep: View {
    @Bindable var vm: OnboardingViewModel

    private let rows: [LifeCategory] = [.sleep, .work, .commute, .eating, .phone]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("A typical day.")
                .font(Typography.title)
                .foregroundStyle(Palette.text)
                .padding(.top, Spacing.s)
            Text("Hours, roughly. Be honest about the phone.")
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary)

            DayStrip(hours: vm.hours)
                .frame(height: 6)
                .padding(.vertical, Spacing.s)

            ForEach(rows) { category in
                HourRow(category: category, vm: vm)
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline) {
                Text("Free").labelStyle()
                Spacer()
                Text(format(vm.hours.freePerDay))
                    .font(Typography.number)
                    .foregroundStyle(Palette.amber)
                Text("h").font(Typography.caption).foregroundStyle(Palette.textSecondary)
            }
            PrimaryButton(title: "Continue") { withAnimation(Motion.slow) { vm.next() } }
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
    }

    private func format(_ h: Double) -> String { h.formatted(.number.precision(.fractionLength(0...1))) }
}

private struct HourRow: View {
    let category: LifeCategory
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        let value = vm.hours.hours(for: category)
        HStack {
            Text(category.label)
                .font(Typography.body)
                .foregroundStyle(Palette.text)
            Spacer()
            StepButton(systemName: "minus", isEnabled: value > 0) { vm.adjust(category, by: -0.5) }
            Text(value.formatted(.number.precision(.fractionLength(0...1))))
                .font(Typography.number)
                .foregroundStyle(Palette.text)
                .frame(minWidth: 56)
            StepButton(systemName: "plus", isEnabled: vm.hours.total < 24) { vm.adjust(category, by: 0.5) }
        }
    }
}

private struct DayStrip: View {
    let hours: DailyHours
    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 2) {
                ForEach(LifeCategory.editable + [.free]) { c in
                    let h = hours.hours(for: c)
                    if h > 0 {
                        Rectangle()
                            .fill(Palette.fill(for: c))
                            .frame(width: max(0, (geo.size.width - 10) * h / max(24, hours.total)))
                    }
                }
                Spacer(minLength: 0)
            }
            .animation(Motion.fade, value: hours)
        }
        .clipShape(Capsule())
    }
}

// MARK: - Step 3: the reveal

private struct RevealStep: View {
    let vm: OnboardingViewModel
    @State private var recolor = 0.0
    @State private var showCopy = false
    @State private var showLegend = false
    @State private var showButton = false

    var body: some View {
        VStack(spacing: Spacing.m) {
            LifeGrid(snapshot: vm.snapshot, segments: vm.segments, recolorProgress: recolor, showsPulse: true)
                .frame(maxHeight: 400)
                .padding(.top, Spacing.s)

            VStack(spacing: Spacing.m) {
                (Text("You have about ")
                 + Text("\(vm.leisureWeeks.grouped)").foregroundColor(Palette.amber).font(Font.system(size: 34, weight: .regular).monospacedDigit())
                 + Text(" free weeks left, after sleep, work, and everything else."))
                    .font(Typography.headline)
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .opacity(showCopy ? 1 : 0)

                legend.opacity(showLegend ? 1 : 0)
            }
            .padding(.top, Spacing.s)

            Spacer(minLength: 0)

            PrimaryButton(title: "Continue") { withAnimation(Motion.slow) { vm.next() } }
                .opacity(showButton ? 1 : 0)
                .disabled(!showButton)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
        .task {
            recolor = 0; showCopy = false; showLegend = false; showButton = false
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(Motion.reveal) { recolor = 1 }
            try? await Task.sleep(for: .milliseconds(4100))
            Haptics.settle()
            withAnimation(.easeOut(duration: 1.4)) { showCopy = true }
            try? await Task.sleep(for: .milliseconds(1200))
            withAnimation(.easeOut(duration: 1.0)) { showLegend = true; showButton = true }
        }
    }

    private var legend: some View {
        FlowLayout(spacing: Spacing.m) {
            ForEach(vm.segments.filter { $0.category != .free }) { s in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 1.5).fill(Palette.fill(for: s.category)).frame(width: 7, height: 7)
                    Text(s.category.label.components(separatedBy: " ")[0])
                        .font(Typography.caption).foregroundStyle(Palette.textSecondary).lineLimit(1).fixedSize()
                }
            }
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 1.5).fill(Palette.amber).frame(width: 7, height: 7)
                Text("Free").font(Typography.caption).foregroundStyle(Palette.textSecondary)
            }
        }
    }
}

// MARK: - Step 4: what do you want more of

private struct WantMoreStep: View {
    @Bindable var vm: OnboardingViewModel
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text("What do you want more of?")
                .font(Typography.title)
                .foregroundStyle(Palette.text)
                .padding(.top, Spacing.s)

            FlowLayout(spacing: 10) {
                ForEach(OnboardingViewModel.wantMoreOptions, id: \.self) { option in
                    let on = vm.wantMore.contains(option)
                    Button {
                        Haptics.soft()
                        withAnimation(Motion.fade) { vm.toggleWantMore(option) }
                    } label: {
                        Text(option)
                            .font(Typography.body)
                            .foregroundStyle(on ? Palette.background : Palette.text)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(on ? Palette.text : .clear, in: Capsule())
                            .overlay(Capsule().stroke(Palette.hairline, lineWidth: on ? 0 : 1))
                    }
                }
            }

            Spacer(minLength: 0)
            PrimaryButton(title: "Done") { onDone() }
        }
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
    }
}
