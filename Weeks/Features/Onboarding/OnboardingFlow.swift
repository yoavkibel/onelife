import SwiftUI
import SwiftData

struct OnboardingFlow: View {
    @Environment(\.modelContext) private var context
    @State private var vm = OnboardingViewModel()
    var body: some View {
        Group {
            switch vm.step {
            case .splash: SplashStep(vm: vm)
            case .welcome: WelcomeStep(vm: vm)
            case .season: SeasonStep(vm: vm)
            case .birthday: BirthdayStep(vm: vm)
            case .horizon: HorizonStep(vm: vm)
            case .phone: PhoneStep(vm: vm)
            case .day: DayStep(vm: vm)
            case .zoom: ZoomStep(vm: vm)
            case .grow: GrowStep(vm: vm)
            case .winBack: WinBackStep(vm: vm)
            case .forecast: ForecastStep(vm: vm)
            case .pulls: PullsStep(vm: vm)
            case .intervention: InterventionStep(vm: vm)
            case .tryBreathe: TryBreatheStep(vm: vm)
            case .tryChoose: TryChooseStep(vm: vm)
            case .goodHands: GoodHandsStep(vm: vm)
            case .screenTime: ScreenTimeStep(vm: vm)
            case .wake: WakeStep(vm: vm)
            case .challenge: ChallengeStep(vm: vm)
            case .notifications: NotificationsStep(vm: vm)
            case .growing: GrowingStep(vm: vm)
            case .planReady: PlanReadyStep(vm: vm)
            case .save: SaveStep(vm: vm)
            case .paywall: PaywallStep(vm: vm) { vm.finish(in: context) }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: vm.step)
    }
}

// MARK: - Shared layout

/// Back button and progress, then the body and footer.
private struct Page<Content: View, Footer: View>: View {
    let vm: OnboardingViewModel
    var spacing: CGFloat = 12
    var alignment: HorizontalAlignment = .center
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button { vm.back() } label: {
                    Text("←").type(.option).frame(width: 40, height: 40).background(OL.card, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back")
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(OL.line)
                        Capsule().fill(OL.ink).frame(width: proxy.size.width * progress)
                    }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 24)
            .frame(height: 52)
            Screen(spacing: spacing, alignment: alignment) {
                Color.clear.frame(height: 8).padding(.bottom, -spacing)
                content
            } footer: {
                footer
            }
        }
        .background(.white)
    }

    /// Figma's bar fills by a twentieth per screen; screens 08–12 and 25 have no bar.
    private var progress: CGFloat {
        let steps: [OnboardingViewModel.Step] = [
            .season, .birthday, .horizon, .phone, .day, .grow, .winBack, .forecast, .pulls, .intervention,
            .tryBreathe, .tryChoose, .goodHands, .screenTime, .wake, .challenge, .notifications, .planReady, .save,
        ]
        return CGFloat((steps.firstIndex(of: vm.step) ?? 0) + 1) / 20
    }
}

private struct ContinueFooter: View {
    var title = "Continue"
    let action: () -> Void

    var body: some View {
        ButtonFooter { PrimaryButton(title, action: action) }
    }
}

/// Title and grey line, leading or centered.
private struct Heading: View {
    let title: String
    var detail: String?
    var centered = false

    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: 12) {
            Text(title).type(.title)
            if let detail { Text(detail).type(.body, OL.muted) }
        }
        .multilineTextAlignment(centered ? .center : .leading)
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }
}

/// A selectable row: icon in a white circle, title and optional detail.
private struct OptionRow: View {
    var icon: String?
    let title: String
    var detail: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if let icon { Icon(icon, 20) } else { Color.clear.frame(width: 20, height: 20) }
                }
                .frame(width: 40, height: 40)
                .background(.white, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).type(.option, selected ? .white : OL.ink)
                    if let detail { Text(detail).type(.caption, selected ? OL.line : OL.muted) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .softCard(fill: selected ? OL.ink : OL.card)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A white pill floating over a photo, like a notification.
private struct FloatingNote: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 10) {
            IconCircle(icon: icon, diameter: 36, iconSize: 18, fill: OL.card)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).type(.option)
                Text(detail).type(.caption, OL.muted)
            }
        }
        .padding(.init(top: 12, leading: 12, bottom: 12, trailing: 16))
        .card(radius: 18, shadow: 0.1)
    }
}

private struct PhotoCard: View {
    let name: String
    let height: CGFloat

    var body: some View {
        Color.clear
            .frame(height: height)
            .overlay { Image("Photos/\(name)").resizable().scaledToFill() }
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .accessibilityHidden(true)
    }
}

/// The soft gradient disc with a dotted inner circle.
private struct GradientDisc<Center: View>: View {
    let diameter: CGFloat
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(stops: [
                .init(color: Color(hex: 0xD5E9DD), location: 0), .init(color: Color(hex: 0xDCE6F2), location: 0.35),
                .init(color: Color(hex: 0xF3E9DC), location: 0.65), .init(color: Color(hex: 0xD5E9DD), location: 1),
            ], center: .center))
            ForEach(0..<18) { dot in
                Circle().fill(OL.ink.opacity(0.25))
                    .frame(width: 3, height: 3)
                    .offset(x: diameter * 0.35)
                    .rotationEffect(.degrees(Double(dot) * 20))
            }
            center
        }
        .frame(width: diameter, height: diameter)
    }
}

/// A column that snaps between values, showing two either side of the selection.
private struct Wheel: View {
    @Binding var index: Int
    let count: Int
    var selectedFont = TextStyle.h2
    let label: (Int) -> String
    let accessibilityName: String
    var rowHeight: CGFloat = 37
    @State private var dragStart: Int?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(-2...2, id: \.self) { offset in
                let value = index + offset
                Text(value >= 0 && value < count ? label(value) : " ")
                    .type(offset == 0 ? selectedFont : .body, offset == 0 ? OL.ink : OL.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: offset == 0 ? rowHeight + 7 : rowHeight)
                    .opacity(abs(offset) == 2 ? 0.45 : 1)
                    .contentShape(Rectangle())
                    .onTapGesture { index = clamp(value) }
            }
        }
        .gesture(DragGesture()
            .onChanged { drag in
                let start = dragStart ?? index
                dragStart = start
                let new = clamp(start - Int((drag.translation.height / rowHeight).rounded()))
                if new != index {
                    index = new
                    Haptics.soft()
                }
            }
            .onEnded { _ in dragStart = nil })
        .accessibilityElement()
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(label(index))
        .accessibilityAdjustableAction { index = clamp(index + ($0 == .increment ? 1 : -1)) }
    }

    private func clamp(_ value: Int) -> Int { min(count - 1, max(0, value)) }
}

// MARK: - 01, 02

private struct SplashStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: 20) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<3) { row in
                    GridRow {
                        ForEach(0..<3) { column in
                            let index = row * 3 + column
                            RoundedRectangle(cornerRadius: 3)
                                .fill(index < 4 ? OL.ink : index == 4 ? OL.green : OL.line)
                                .frame(width: 16, height: 16)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
            Text("onelife").type(.title)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
        .contentShape(Rectangle())
        .onTapGesture { vm.next() }
        .task {
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { vm.next() }
        }
    }
}

private struct WelcomeStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image("Photos/WelcomeHero")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 508)
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Stop scrolling past\nyour own life").type(.title)
                Text("Other apps count your screen time. Onelife steps in and asks you to own it.")
                    .type(.body, OL.muted)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            ButtonFooter {
                PrimaryButton("Get started") { vm.next() }
                Text("No account needed. Saved on this iPhone.").type(.body)
            }
        }
        .background(.white)
    }
}

// MARK: - 03–07

private struct SeasonStep: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm, spacing: 10) {
            Heading(title: "What season of life are you currently in?", detail: "Every season has room to grow.")
            Color.clear.frame(height: 6)
            ForEach([("book", "Studying", "Classes, exams, late nights"), ("work", "Working", "Meetings and deadlines"),
                     ("heart", "Caring for others", "Family comes first"), ("sun", "Retired", "Time to enjoy"),
                     ("compass", "Figuring it out", "Between chapters")], id: \.1) { icon, title, detail in
                OptionRow(icon: icon, title: title, detail: detail, selected: vm.season == title) { vm.choose(season: title) }
            }
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct BirthdayStep: View {
    @Bindable var vm: OnboardingViewModel
    private let calendar = Calendar.current
    private let firstYear = 1920

    var body: some View {
        let parts = calendar.dateComponents([.year, .month, .day], from: vm.birthdate)
        let thisYear = calendar.component(.year, from: Date())
        let days = calendar.range(of: .day, in: .month, for: vm.birthdate)?.count ?? 31
        Page(vm: vm, spacing: 4) {
            Heading(title: "When did your story start?", detail: "We count your weeks from this day.")
            Color.clear.frame(height: 70)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(OL.card).frame(height: 44)
                HStack(spacing: 0) {
                    Wheel(index: binding(\.month, offset: 1), count: 12,
                          label: { calendar.monthSymbols[$0] }, accessibilityName: "Month")
                    Wheel(index: binding(\.day, offset: 1), count: days,
                          label: { "\($0 + 1)" }, accessibilityName: "Day")
                    Wheel(index: binding(\.year, offset: firstYear), count: thisYear - firstYear + 1,
                          label: { String($0 + firstYear) }, accessibilityName: "Year")
                }
            }
            .id("\(parts.year ?? 0)-\(parts.month ?? 0)")
        } footer: {
            ContinueFooter { vm.next() }
        }
    }

    /// One date component as a wheel position, keeping the date real and not in the future.
    private func binding(_ component: WritableKeyPath<DateComponents, Int?>, offset: Int) -> Binding<Int> {
        Binding {
            (calendar.dateComponents([.year, .month, .day], from: vm.birthdate)[keyPath: component] ?? offset) - offset
        } set: { value in
            var parts = calendar.dateComponents([.year, .month, .day], from: vm.birthdate)
            parts[keyPath: component] = value + offset
            let day = parts.day ?? 1
            parts.day = 1
            guard let month = calendar.date(from: parts),
                  let length = calendar.range(of: .day, in: .month, for: month)?.count else { return }
            parts.day = min(day, length)
            if let date = calendar.date(from: parts) { vm.birthdate = min(date, Date()) }
        }
    }
}

private struct HorizonStep: View {
    @Bindable var vm: OnboardingViewModel
    @State private var dragStart: Int?

    var body: some View {
        Page(vm: vm) {
            Heading(title: "How far are you planning to go?", detail: "Aim high. You can change this any time.",
                    centered: true)
            PhotoCard(name: "PhotoGarden", height: 240)
            Text("\(vm.lifespanYears)").type(.hero)
            Text("years").type(.caption, OL.muted)
            ruler
        } footer: {
            ContinueFooter { vm.next() }
        }
    }

    /// One tick per year, scrolling under a fixed marker.
    private var ruler: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width / 2 + 2, height: size.height)),
                         with: .color(OL.card))
            let center = size.width / 2
            for age in 50...120 {
                let x = center + CGFloat(age - vm.lifespanYears) * 6
                guard x >= 0, x <= size.width else { continue }
                let height: CGFloat = age % 5 == 0 ? 30 : 18
                context.fill(Path(CGRect(x: x, y: (size.height - height) / 2, width: 1, height: height)),
                             with: .color(x < center ? OL.ink : OL.muted))
            }
            context.fill(Path(CGRect(x: center - 1, y: 2, width: 2, height: 52)), with: .color(OL.ink))
        }
        .frame(height: 56)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                let start = dragStart ?? vm.lifespanYears
                dragStart = start
                let new = min(120, max(50, start - Int((drag.translation.width / 6).rounded())))
                if new != vm.lifespanYears {
                    vm.lifespanYears = new
                    Haptics.soft()
                }
            }
            .onEnded { _ in dragStart = nil })
        .accessibilityElement()
        .accessibilityLabel("Years")
        .accessibilityValue("\(vm.lifespanYears)")
        .accessibilityAdjustableAction {
            vm.lifespanYears = min(120, max(50, vm.lifespanYears + ($0 == .increment ? 1 : -1)))
        }
    }
}

private func hoursText(_ hours: Double) -> String {
    hours.formatted(.number.precision(.fractionLength(0...1)))
}

/// A labelled slider on a grey card.
private struct HourSlider: View {
    let title: String
    let unit: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let color: Color
    var valueColor: Color?

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(title).type(.option)
                Spacer()
                Text("\(hoursText(value)) \(unit)").type(.option, valueColor ?? color)
            }
            OLSlider(value: $value, range: range, step: 0.5, color: color, trackHeight: 10, knob: 28,
                     knobBorder: color, label: title)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .softCard(radius: 20)
    }
}

private func hourBinding(_ vm: OnboardingViewModel, _ category: LifeCategory) -> Binding<Double> {
    Binding { vm.hours.hours(for: category) } set: { vm.hours.adjust(category, by: $0 - vm.hours.hours(for: category)) }
}

private struct PhoneStep: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        let phone = vm.hours.hours(for: .phone)
        let months = Int((phone * 365 / 24 / 30).rounded())
        Page(vm: vm) {
            Heading(title: "How long is your phone open each day?", detail: "No judgment. This is your starting line.")
            Color.clear.frame(height: 8)
            Ring(progress: phone / 24, color: OL.coral, diameter: 220) {
                VStack(spacing: 0) {
                    Text("\(hoursText(phone)) h").type(.h2)
                    Text("of your day").type(.caption, OL.muted)
                }
            }
            Color.clear.frame(height: 8)
            HourSlider(title: "Phone", unit: "hours", value: hourBinding(vm, .phone), range: 0...12, color: OL.coral)
            Text("That is about \(months) month\(months == 1 ? "" : "s") a year. Plenty to win back.")
                .type(.caption, OL.green)
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct DayStep: View {
    @Bindable var vm: OnboardingViewModel

    private let parts: [(LifeCategory, Color)] = [
        (.sleep, OL.ink), (.work, OL.green), (.commute, Color(hex: 0x9CBBA7)), (.eating, OL.sun), (.phone, OL.coral),
    ]

    var body: some View {
        Page(vm: vm, spacing: 8) {
            Text("Shape your typical day").type(.title)
            donut
            ForEach(parts.filter { $0.0 != .phone }, id: \.0) { category, color in
                HourSlider(title: category == .work ? "Work or study" : category.label, unit: "h",
                           value: hourBinding(vm, category), range: 0...12, color: color,
                           valueColor: category == .sleep || category == .eating ? OL.ink : color)
            }
        } footer: {
            ContinueFooter(title: "Show me my weeks") { vm.next() }
        }
    }

    private var donut: some View {
        ZStack {
            Circle().strokeBorder(OL.greenTint, lineWidth: 14)
            ForEach(parts.indices, id: \.self) { index in
                let before = parts.prefix(index).reduce(0) { $0 + vm.hours.hours(for: $1.0) }
                let total = max(24, vm.hours.total)
                Circle().inset(by: 7)
                    .trim(from: before / total, to: (before + vm.hours.hours(for: parts[index].0)) / total)
                    .stroke(parts[index].1, lineWidth: 14)
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text("\(hoursText(vm.hours.freePerDay)) h").type(.h2)
                Text("free now").type(.caption, OL.muted)
            }
        }
        .frame(width: 150, height: 150)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 08–12

/// The whole life as squares, zooming in on the free weeks. Tap to move on.
private struct ZoomStep: View {
    let vm: OnboardingViewModel
    #if DEBUG
    // Launch arg `-zoomPhase 0...4`. Debug builds only.
    @State private var phase = UserDefaults.standard.integer(forKey: "zoomPhase")
    #else
    @State private var phase = 0
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let snapshot = vm.snapshot
        // Figma's grid frames on a 393pt wide screen: width and top-left corner.
        let frames: [(CGFloat, CGPoint)] = [
            (300, CGPoint(x: 46, y: 200)), (300, CGPoint(x: 46, y: 200)), (560, CGPoint(x: -84, y: -134)),
            (760, CGPoint(x: -184, y: -800)), (760, CGPoint(x: -184, y: -800)),
        ]
        ZStack(alignment: .top) {
            Color.white
            GeometryReader { proxy in
                let (width, origin) = frames[phase]
                let scale = proxy.size.width / 393
                ZoomGrid(total: snapshot.totalWeeks, lived: snapshot.currentIndex,
                         free: vm.freeWeeks, bonus: vm.weeksWon, phase: phase)
                    .frame(width: 760, height: 760 / 52 * CGFloat(vm.lifespanYears))
                    .scaleEffect(width / 760, anchor: .topLeading)
                    .offset(x: origin.x * scale, y: origin.y * scale)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text(title).type(.title)
                if let detail { Text(detail).type(.body, OL.muted) }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, minHeight: 144, alignment: .top)
            .background(Color.white.ignoresSafeArea(edges: .top))
        }
        .contentShape(Rectangle())
        .onTapGesture { advance() }
        .accessibilityAction { advance() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if phase == 4 {
                ButtonFooter { PrimaryButton("Help me get there") { vm.next() } }
                    .padding(.top, 30)
                    .background(.white)
            }
        }
        .task(id: phase) {
            guard phase < 4 else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { advance() }
        }
    }

    private func advance() {
        guard phase < 4 else { return }
        Haptics.soft()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.2)) { phase += 1 }
    }

    private var title: String {
        switch phase {
        case 0: "Here is your whole life"
        case 1: "\(vm.snapshot.weeksLeft.grouped) weeks still to write"
        case 2: "Let’s zoom in"
        case 3: "\(vm.freeWeeks.grouped) free weeks"
        default: "With your plan, you’ll gain \(vm.weeksWon.grouped) more weeks."
        }
    }

    private var detail: String? {
        switch phase {
        case 0: "Every square is one week."
        case 1: "The past is done. Look at what is ahead."
        case 2: "Sleep, work and errands take their share."
        case 3: "Yours to spend on anything you love."
        default: nil
        }
    }
}

private struct ZoomGrid: View {
    let total: Int
    let lived: Int
    let free: Int
    let bonus: Int
    let phase: Int

    var body: some View {
        Canvas { context, size in
            let pitch = size.width / 52
            for index in 0..<total {
                let rect = CGRect(x: CGFloat(index % 52) * pitch, y: CGFloat(index / 52) * pitch,
                                  width: pitch * 0.76, height: pitch * 0.76)
                context.fill(Path(rect), with: .color(color(index)))
            }
        }
    }

    private func color(_ index: Int) -> Color {
        if index == lived { return OL.coral }
        if index < lived { return OL.ink.opacity(phase == 0 ? 1 : phase == 1 ? 0.12 : 0.1) }
        let isFree = index >= total - free
        let isBonus = !isFree && index >= total - free - bonus
        let green = OL.green
        switch phase {
        case 0: return green.opacity(0.25)
        case 1: return green
        case 2: return green.opacity(isFree ? 1 : 0.28)
        case 3: return green.opacity(isFree ? 1 : 0.18)
        default: return isFree ? green : isBonus ? Color(hex: 0x6FBF73) : green.opacity(0.18)
        }
    }
}

// MARK: - 13–17

private struct GrowStep: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm) {
            Heading(title: "What do you want to grow?", detail: "Pick as many as you like.")
            Color.clear.frame(height: 6)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(zip(["users", "move", "book", "tool", "moon", "home"], WantMore.options)), id: \.1) { icon, title in
                    let selected = vm.wantMore.contains(title)
                    Button { vm.wantMore.formSymmetricDifference([title]) } label: {
                        VStack(alignment: .leading, spacing: 28) {
                            IconCircle(icon: icon)
                            Text(title).type(.option, selected ? .white : OL.ink)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .softCard(radius: 20, fill: selected ? OL.ink : OL.card)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct WinBackStep: View {
    @Bindable var vm: OnboardingViewModel
    private let options = [15, 30, 60, 90, 120, 150, 180]

    var body: some View {
        Page(vm: vm) {
            Heading(title: "How much time will you take back?", detail: "Small is powerful. Drag to see it grow.")
            Text(amount).type(.hero, OL.green)
            Text("every day = \(vm.weeksWon.grouped) more free weeks").type(.caption, OL.muted)
            squares
            VStack(spacing: 12) {
                slider
                HStack {
                    Text("15 min").type(.caption, OL.muted)
                    Spacer()
                    Text("1 h").type(.caption, OL.muted)
                    Spacer()
                    Text("3 h").type(.caption, OL.muted)
                }
            }
            .padding(16)
            .softCard(radius: 22)
        } footer: {
            ContinueFooter(title: "Plant these weeks") { vm.next() }
        }
    }

    private var amount: String {
        vm.minutesBack < 60 ? "\(vm.minutesBack) m" : "\(hoursText(Double(vm.minutesBack) / 60)) h"
    }

    /// One square per week won, 26 to a row.
    private var squares: some View {
        VStack(spacing: 14) {
            Canvas { context, _ in
                for index in 0..<min(vm.weeksWon, 26 * 7) {
                    let rect = CGRect(x: CGFloat(index % 26) * 13, y: CGFloat(index / 26) * 14, width: 11, height: 11)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2.5), with: .color(OL.green))
                }
            }
            .frame(width: 336, height: CGFloat(max(1, min(7, (vm.weeksWon + 25) / 26))) * 14)
            Text("Each square is a week you get back").type(.caption, OL.muted)
        }
        .frame(height: 170)
        .accessibilityHidden(true)
    }

    private var slider: some View {
        OLSlider(value: Binding {
            Double(options.firstIndex(of: vm.minutesBack) ?? 2)
        } set: {
            vm.minutesBack = options[Int($0)]
        }, range: 0...6, color: OL.green, trackHeight: 10, knob: 28, knobBorder: OL.green, label: "Time taken back")
    }
}

private struct ForecastStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm) {
            Heading(title: "One change, a different life",
                    detail: "Free weeks from now to age \(vm.lifespanYears). The totals are yours.")
            VStack(spacing: 8) {
                HStack(spacing: 14) {
                    key(OL.green, "With your intervention")
                    key(OL.muted, "On autopilot")
                    Spacer(minLength: 0)
                }
                Image("Photos/ForecastChart").resizable().scaledToFit()
                    .accessibilityLabel("Free weeks rise faster with your intervention than on autopilot")
                HStack {
                    Text("Age \(vm.snapshot.currentIndex / 52)").type(.caption, OL.muted)
                    Spacer()
                    Text("Age \(vm.lifespanYears)").type(.caption, OL.muted)
                }
            }
            .padding(16)
            .softCard(radius: 22)
            HStack(spacing: 12) {
                stat(vm.freeWeeks + vm.weeksWon,
                     "weeks with \(vm.minutesBack < 60 ? "\(vm.minutesBack) m" : "\(hoursText(Double(vm.minutesBack) / 60)) h") back",
                     OL.green)
                stat(vm.freeWeeks, "weeks on autopilot", OL.muted)
            }
        } footer: {
            ContinueFooter(title: "I want the green line") { vm.next() }
        }
    }

    private func key(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).type(.caption, OL.muted)
        }
    }

    private func stat(_ value: Int, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.grouped).type(.title, color)
            Text(label).type(.caption, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(radius: 22)
    }
}

private struct PullsStep: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm, spacing: 10) {
            Heading(title: "What pulls you off course?", detail: "Naming them is the first step.")
            Color.clear.frame(height: 6)
            ForEach([("bed", "Scrolling in bed"), ("phone", "Opening apps on autopilot"), ("moon", "Late nights"),
                     ("compass", "No plan for free time"), ("clock", "Hitting snooze"), ("spark", "Boredom")],
                    id: \.1) { icon, title in
                OptionRow(icon: icon, title: title, selected: vm.distractions.contains(title)) {
                    vm.distractions.formSymmetricDifference([title])
                }
            }
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct InterventionStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm) {
            Heading(title: "Meet your intervention", detail: "One small interruption at the moment it matters.")
            PhotoCard(name: "PhotoPhoneDown", height: 270)
                .overlay(alignment: .bottomLeading) {
                    FloatingNote(icon: "pause", title: "Instagram is paused", detail: "Take one breath first")
                        .padding(16)
                }
            row(1, "Wake", "A short win to start your day")
            row(2, "Pause", "A breath before a paused app")
            row(3, "Choose", "You decide what the moment is for")
        } footer: {
            ContinueFooter(title: "Try a pause") { vm.next() }
        }
    }

    private func row(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Text("\(number)").type(.caption, .white).frame(width: 30, height: 30).background(OL.ink, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(title).type(.option)
                Text(detail).type(.caption, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 18–20

private struct TryBreatheStep: View {
    let vm: OnboardingViewModel
    @State private var seconds = 4
    @State private var inhaling = true

    var body: some View {
        Page(vm: vm) {
            Text(inhaling ? "Breathe in" : "Breathe out").type(.title)
            Text("4 seconds in, 4 seconds out").type(.body, OL.muted)
            Color.clear.frame(height: 70)
            ZStack {
                Circle().fill(OL.green.opacity(0.05)).frame(width: 320, height: 320)
                Circle().fill(OL.green.opacity(0.08)).frame(width: 270, height: 270)
                GradientDisc(diameter: 220) { Text("\(seconds)").type(.hero) }
            }
        } footer: {
            ContinueFooter(title: "That felt good") { vm.next() }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                if seconds > 1 {
                    seconds -= 1
                } else {
                    seconds = 4
                    inhaling.toggle()
                }
            }
        }
    }
}

private struct TryChooseStep: View {
    let vm: OnboardingViewModel
    @State private var choice = "Text a friend"

    var body: some View {
        Page(vm: vm, spacing: 10) {
            GradientDisc(diameter: 150) { Icon("pause", 51) }
            Color.clear.frame(height: 6)
            Heading(title: "You were about to open Instagram", detail: "What is this moment for?", centered: true)
            Color.clear.frame(height: 6)
            ForEach([("msg", "Text a friend", "2 minutes"), ("move", "Stretch outside", "5 minutes"),
                     ("book", "Read one page", "3 minutes")], id: \.1) { icon, title, detail in
                OptionRow(icon: icon, title: title, detail: detail, selected: choice == title) { choice = title }
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("Do this instead") { vm.next() }
                Button { vm.next() } label: { Text("Open Instagram anyway").type(.caption, OL.muted) }
                    .buttonStyle(PressStyle())
            }
        }
    }
}

private struct GoodHandsStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm) {
            Color.clear.frame(height: 30)
            GradientDisc(diameter: 210) { Icon("heart", 71) }
            Color.clear.frame(height: 20)
            Heading(title: "You’re in good hands",
                    detail: "No streak shaming. No guilt. A kind nudge, then you decide.", centered: true)
            Color.clear.frame(height: 20)
            VStack(spacing: 6) {
                Icon("lock", 20)
                Text("Your answers are yours").type(.option)
                Text("Never sold. Saved on this iPhone.").type(.caption, OL.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .softCard()
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

// MARK: - 21–24

private struct ScreenTimeStep: View {
    @Bindable var vm: OnboardingViewModel
    @State private var accessFailed = false
    @State private var requesting = false

    var body: some View {
        Page(vm: vm) {
            Heading(title: "Let Onelife step in",
                    detail: "Tap the apps you want to pause. Screen Time access is for blocking websites.")
            diagram
        } footer: {
            ButtonFooter {
                PrimaryButton("Allow Screen Time", action: allow)
                Button { vm.next() } label: { Text("Not now").type(.caption, OL.muted) }
                    .buttonStyle(PressStyle())
            }
        }
        .alert("Screen Time access isn't available.", isPresented: $accessFailed) {
            Button("Continue") { vm.next() }
        } message: {
            Text("Websites won't be blocked. It may have been declined, or this build lacks the Family Controls capability. Everything else works.")
        }
    }

    private func allow() {
        guard !requesting else { return }
        requesting = true
        Task {
            try? await WebBlocker.requestAccess()
            requesting = false
            if WebBlocker.isAuthorized { vm.next() } else { accessFailed = true }
        }
    }

    private var diagram: some View {
        ZStack(alignment: .topLeading) {
            Circle().fill(OL.card).frame(width: 300, height: 300).offset(x: 22, y: 20)
            Rectangle().fill(OL.ink).frame(width: 2, height: 100).offset(x: 172, y: 120)
            tile("clock", .white, OL.ink).offset(x: 130, y: 56)
            tile("pause", OL.ink, .white).offset(x: 130, y: 200)
            IconCircle(icon: "check", diameter: 28, iconSize: 16, fill: OL.ink, color: .white).offset(x: 158, y: 156)
            pill("Instagram").offset(x: 12, y: 90)
            pill("TikTok").offset(x: 40, y: 190)
            pill("YouTube").offset(x: 248, y: 130)
            pill("Reddit").offset(x: 236, y: 250)
        }
        .frame(width: 345, height: 340, alignment: .topLeading)
    }

    private func tile(_ icon: String, _ fill: Color, _ color: Color) -> some View {
        Icon(icon, 36, color)
            .frame(width: 84, height: 84)
            .softCard(radius: 22, fill: fill)
            .shadow(color: .black.opacity(0.08), radius: 10, y: 6)
    }

    private func pill(_ title: String) -> some View {
        let selected = vm.pausedApps.contains(title)
        return Button { vm.pausedApps.formSymmetricDifference([title]) } label: {
            let text = Text(title).type(.caption, selected ? .white : OL.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            if selected {
                text.softCard(radius: 17, fill: OL.ink)
            } else {
                text.card(radius: 17, shadow: 0.08)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Pause \(title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct WakeStep: View {
    @Bindable var vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm, spacing: 10) {
            Heading(title: "When does your day begin?", detail: "Your first intervention meets you there.")
            PhotoCard(name: "PhotoMorning", height: 250)
                .overlay(alignment: .bottomLeading) {
                    FloatingNote(icon: "sun", title: "Morning win · \(vm.wakeHour):00",
                                 detail: "One small win to start")
                        .padding(16)
                }
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(OL.card).frame(height: 44)
                Wheel(index: $vm.wakeHour, count: 24, selectedFont: .title,
                      label: { String(format: "%02d : 00", $0) }, accessibilityName: "Wake time", rowHeight: 29)
            }
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct ChallengeStep: View {
    @Bindable var vm: OnboardingViewModel
    @State private var settingUp = false
    @State private var continuing = false
    @State private var accessOff = false
    @AppStorage(BrushDetector.electricKey) private var electric = false

    var body: some View {
        Page(vm: vm, spacing: 10) {
            Heading(title: "Pick your morning win", detail: "Finish it and your day starts.")
            Color.clear.frame(height: 8)
            ForEach(ChallengeKind.available) { kind in
                let (icon, title, detail) = row(kind)
                OptionRow(icon: icon, title: title, detail: detail, selected: vm.challenge == kind) {
                    vm.challenge = kind
                }
            }
            if vm.challenge == .brushTeeth { BrushPicker(electric: $electric) }
        } footer: {
            ContinueFooter {
                if vm.challenge == .objectScan && RegisteredObject.load() == nil { settingUp = true }
                else { proceed() }
            }
        }
        // Moves on whether the object was set up or left for later.
        .fullScreenCover(isPresented: $settingUp, onDismiss: proceed) {
            NavigationStack { ObjectSetupView(cancelTitle: "Later") {} }
        }
        .alert("Access is off", isPresented: $accessOff) {
            Button("Continue") { vm.next() }
        } message: {
            Text("Allow it in iOS Settings, or switch to math in the morning.")
        }
    }

    private func proceed() {
        guard !continuing else { return }
        continuing = true
        Task {
            if await ChallengeAccess.request(for: vm.challenge) { vm.next() }
            else { accessOff = true }
        }
    }

    private func row(_ kind: ChallengeKind) -> (String?, String, String) {
        switch kind {
        case .mathSprint: ("math", "Mental math", "A quick sprint to wake your head")
        case .pushups: ("weight", "Pushups", "Get your body going")
        case .objectScan: ("qr", "Scan an object", "Find something away from your bed")
        case .brushTeeth: (nil, "Brush teeth", "Two minutes in front of the camera")
        case .walk: ("walk", "Walk", "A few steps to get moving")
        case .daylight: ("sun", "Daylight", "Show the camera some daylight")
        case .sentence: ("book", "One sentence", "What is today for?")
        }
    }
}

private struct NotificationsStep: View {
    let vm: OnboardingViewModel
    @State private var denied = false

    var body: some View {
        Page(vm: vm) {
            ZStack(alignment: .topLeading) {
                FloatingNote(icon: "spark", title: "Your week is complete", detail: "Take a minute to look back")
                    .opacity(0.6)
                    .offset(x: 40, y: 70)
                FloatingNote(icon: "bell", title: "Morning win", detail: "Your challenge is ready")
                    .offset(x: 8)
            }
            .frame(maxWidth: .infinity, minHeight: 140, maxHeight: 140, alignment: .topLeading)
            Color.clear.frame(height: 28)
            Heading(title: "Get a nudge when it counts", centered: true)
            Color.clear.frame(height: 8)
            VStack(spacing: 0) {
                Text("“Onelife” would like to send you notifications").type(.option)
                    .multilineTextAlignment(.center)
                    .padding(20)
                HStack(spacing: 0) {
                    answer("Don’t Allow", OL.line, OL.ink) { vm.next() }
                    answer("Allow", OL.ink, .white, action: allow)
                }
            }
            .softCard(radius: 20)
            .clipShape(RoundedRectangle(cornerRadius: 20))
        } footer: {
            ContinueFooter { vm.next() }
        }
        .alert("Notifications are off.", isPresented: $denied) {
            Button("Continue") { vm.next() }
        } message: {
            Text("No reminders will arrive. You can turn them on later in iOS Settings.")
        }
    }

    private func answer(_ title: String, _ fill: Color, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).type(.option, color).frame(maxWidth: .infinity).frame(height: 54).background(fill)
        }
        .buttonStyle(PressStyle())
    }

    private func allow() {
        Task {
            if await Reminders.requestPermission() { vm.next() } else { denied = true }
        }
    }
}

// MARK: - 25–28

private struct GrowingStep: View {
    let vm: OnboardingViewModel
    @State private var percent = 0

    var body: some View {
        VStack(spacing: 12) {
            Text("\(percent)%").type(.hero).monospacedDigit()
            Text("Growing your plan").type(.h2)
            bar(Double(percent) / 100, 8, LinearGradient(colors: [OL.ink, OL.green], startPoint: .leading, endPoint: .trailing))
            Color.clear.frame(height: 8)
            VStack(spacing: 14) {
                row("Your weeks", 0.4, OL.green)
                row("Morning win", 0.6, OL.sun)
                row("Paused apps", 0.8, OL.coral)
                row("Things to grow", 1, Color(hex: 0x9CBBA7))
            }
            .padding(16)
            .softCard(radius: 22)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
        .task {
            while percent < 100 {
                try? await Task.sleep(for: .milliseconds(30))
                if Task.isCancelled { return }
                percent += 1
            }
            vm.next()
        }
    }

    /// Each row fills over its own slice of the whole.
    private func row(_ title: String, _ end: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).type(.caption)
            bar(min(1, max(0, Double(percent) / 100 / end)), 8, color)
        }
    }

    private func bar(_ progress: Double, _ height: CGFloat, _ fill: some ShapeStyle) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(OL.line)
                Capsule().fill(fill).frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: height)
    }
}

private struct PlanReadyStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        let won = vm.weeksWon
        let total = vm.freeWeeks + won
        let phoneGoal = max(0, vm.hours.hours(for: .phone) - Double(vm.minutesBack) / 60)
        Page(vm: vm, spacing: 10) {
            IconCircle(icon: "check", diameter: 32, iconSize: 18, fill: OL.ink, color: .white)
            Heading(title: "Your plan is ready", detail: "Your goal: win back \(timeText) a day, starting tomorrow.", centered: true)
            HStack(spacing: 12) {
                tile("Free weeks", total.grouped, 0.7, OL.green)
                tile("Wake", "\(vm.wakeHour):00", 0.6, OL.sun)
            }
            HStack(spacing: 12) {
                tile("Phone goal", "\(hoursText(phoneGoal)) h", 0.55, OL.coral)
                tile("To pause", "\(vm.pausedApps.count)", vm.pausedApps.isEmpty ? 0 : 0.4, Color(hex: 0x9CBBA7))
            }
            VStack(spacing: 8) {
                HStack {
                    Text("Weeks won back").type(.option)
                    Spacer()
                    Text("+\(won.grouped)").type(.option, OL.green)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(OL.line)
                        Capsule().fill(OL.green).frame(width: proxy.size.width * 0.6)
                    }
                }
                .frame(height: 10)
                .accessibilityHidden(true)
            }
            .padding(16)
            .softCard(radius: 22)
        } footer: {
            ContinueFooter(title: "Let’s get started") { vm.next() }
        }
    }

    private var timeText: String {
        vm.minutesBack < 60 ? "\(vm.minutesBack) minutes" : "\(hoursText(Double(vm.minutesBack) / 60)) hour\(vm.minutesBack == 60 ? "" : "s")"
    }

    private func tile(_ title: String, _ value: String, _ progress: Double, _ color: Color) -> some View {
        VStack(spacing: 12) {
            Text(title).type(.option)
            Ring(progress: progress, color: color, diameter: 100) { Text(value).type(.option) }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .softCard(radius: 22)
        .accessibilityElement(children: .combine)
    }
}

private struct SaveStep: View {
    let vm: OnboardingViewModel

    var body: some View {
        Page(vm: vm) {
            Heading(title: "Saved on this iPhone", detail: "No account needed. Your weeks are stored on this iPhone.",
                    centered: true)
            Color.clear.frame(height: 150)
        } footer: {
            ContinueFooter { vm.next() }
        }
    }
}

private struct PaywallStep: View {
    let vm: OnboardingViewModel
    let finish: () -> Void

    var body: some View {
        Screen(alignment: .center) {
            Text("Start growing your weeks").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            PhotoCard(name: "PhotoFriends", height: 240)
                .overlay(alignment: .bottomLeading) {
                    FloatingNote(icon: "users",
                                 title: "\(vm.freeWeeks.grouped) → \((vm.freeWeeks + vm.weeksWon).grouped) free weeks",
                                 detail: "With \(vm.minutesBack) minutes back a day")
                        .padding(16)
                }
            VStack(spacing: 12) {
                row("lock", "Tomorrow", "Your first morning win")
                row("clock", "This week", "Log the moments you chose")
                row("spark", "Always yours", "Saved on this iPhone")
            }
            .padding(.top, 6)
        } footer: {
            ButtonFooter {
                PrimaryButton("Continue", action: finish)
            }
        }
    }

    private func row(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            IconCircle(icon: icon, diameter: 36, iconSize: 18, fill: OL.ink, color: .white)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).type(.option)
                Text(detail).type(.caption, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
