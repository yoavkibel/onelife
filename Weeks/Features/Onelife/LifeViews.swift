import SwiftUI
import SwiftData
import UserNotifications

/// Chapter colors, by `LifeChapter.colorIndex`.
private let chapterColors = [Color(hex: 0x9CBBA7), OL.sun, OL.coral, OL.green, OL.muted]
private let sage = Color(hex: 0x9CBBA7)

private func chapterColor(_ index: Int) -> Color {
    chapterColors[((index % chapterColors.count) + chapterColors.count) % chapterColors.count]
}

/// The days of a life week, as "Dec 14 – 20, 2026". The interval's end is the next week's first day.
private func weekDates(_ index: Int, birthdate: Date) -> String {
    let range = LifeMath.dateRange(week: index, birthdate: birthdate)
    return (range.start..<range.end.addingTimeInterval(-43_200))
        .formatted(.interval.month(.abbreviated).day().year())
}

private extension UserProfile {
    /// The life week a stored day key falls in.
    func week(_ dayKey: Int) -> Int? { LifeMath.weekIndex(dayKey: dayKey, birthdate: birthdate) }
    func startKey(week: Int) -> Int { LifeMath.weekKey(week: week, birthdate: birthdate) }
}

private extension ModelContext {
    /// Saves, and says whether it worked.
    func saved() -> Bool {
        guard hasChanges else { return true }
        do {
            try save()
            return true
        } catch {
            rollback()
            return false
        }
    }
}

extension UserProfile {
    var snapshot: LifeSnapshot {
        LifeMath.snapshot(birthdate: birthdate, lifespanYears: lifespanYears)
    }

    /// Free weeks ahead, and how many more there would be with one hour less of phone a day.
    var freeWeeks: (now: Int, gain: Int) {
        let now = TimeAllocation.segments(plan: plan, snapshot: snapshot).freeWeeks
        return (now, plan.freeWeeksGained(cuttingPhone: 1, snapshot: snapshot))
    }
}

/// Dots for every week of a life, 52 to a row.
private struct WeekDots: View {
    let total: Int
    let width: CGFloat
    let color: (Int) -> Color

    var body: some View {
        let pitch = width / CGFloat(LifeSnapshot.columns)
        let rows = (total + LifeSnapshot.columns - 1) / LifeSnapshot.columns
        Canvas { context, _ in
            for index in 0..<total {
                let rect = CGRect(x: CGFloat(index % LifeSnapshot.columns) * pitch,
                                  y: CGFloat(index / LifeSnapshot.columns) * pitch,
                                  width: pitch * 0.8, height: pitch * 0.8)
                context.fill(Path(rect), with: .color(color(index)))
            }
        }
        .frame(width: width, height: CGFloat(rows) * pitch)
    }
}

struct LifeView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @Query(sort: \LifeChapter.startDay) private var chapters: [LifeChapter]

    var body: some View {
        let segment = router.lifeSegment
        Screen(photo: segment == .ahead ? "BgSuitcase" : "BgLife", spacing: 12) {
            HStack {
                Text("Life").type(.title)
                Spacer()
                if segment == .now {
                    Button { router.push(.chapters) } label: {
                        Text("Chapters").type(.caption)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .softCard(radius: 16)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .frame(height: 36)
            if segment == .whole {
                Text(chapters.isEmpty ? "Tap any week to open it" : "Your weeks, colored by chapter")
                    .type(.body, OL.green)
            }
            segments
            switch segment {
            case .now: LifeNow(profile: profile)
            case .whole: wholeLife
            case .ahead: LifeAhead(profile: profile)
            }
        } footer: {
            TabBar()
        }
    }

    private var segments: some View {
        HStack(spacing: 0) {
            ForEach(LifeSegment.allCases, id: \.self) { segment in
                let selected = router.lifeSegment == segment
                Button { router.lifeSegment = segment } label: {
                    Text(segment.rawValue).type(.caption, selected ? OL.ink : OL.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .softCard(radius: 11, fill: selected ? .white : .clear)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .softCard(radius: 14)
    }

    private var wholeLife: some View {
        let snapshot = profile.snapshot
        let starts = chapters.map { LifeHistory.startWeek(dayKey: $0.startDay, birthdate: profile.birthdate) }
        let colors = chapters.map { chapterColor($0.colorIndex) }
        let width: CGFloat = 260
        return VStack(spacing: 12) {
            WeekDots(total: snapshot.totalWeeks, width: width) { index in
                if index == snapshot.currentIndex { return OL.ink }
                if index > snapshot.currentIndex { return OL.line }
                return LifeHistory.chapter(forWeek: index, starts: starts).map { colors[$0] } ?? sage.opacity(0.55)
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                if let index = snapshot.index(at: tap.location, width: width) { router.push(.weekDetail(index)) }
            })
            .accessibilityElement()
            .accessibilityLabel("Week \(snapshot.currentWeekNumber.grouped)")
            .accessibilityHint("Opens this week")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { router.push(.weekDetail(snapshot.currentIndex)) }
            FlowLayout(spacing: 8) {
                if chapters.isEmpty { legend(sage.opacity(0.55), "Lived") }
                ForEach(chapters) { legend(chapterColor($0.colorIndex), $0.name) }
                legend(OL.ink, "This week")
                legend(OL.line, "Ahead")
            }
            .frame(width: width)
            if chapters.isEmpty {
                Button { router.push(.chapters) } label: {
                    Text("Color it by chapter").type(.caption, OL.green)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .softCard(radius: 16, fill: OL.greenTint)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .card(shadow: 0)
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).type(.small, OL.sub)
        }
    }
}

/// The last and next twelve weeks.
private struct LifeNow: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @Query(sort: \WeekReview.startDay) private var reviews: [WeekReview]
    @Query(sort: \PlannedWeek.startDay) private var plans: [PlannedWeek]
    @State private var planning: PlanTarget?

    var body: some View {
        VStack(spacing: 12) {
            lastWeeks
            nextWeeks
        }
        .sheet(item: $planning) { target in
            PlanWeekView(profile: profile, week: target.week) { planning = nil }
                .environment(router)
        }
    }

    private var lastWeeks: some View {
        let weeks = LifeHistory.weeks(before: profile.snapshot.currentIndex, count: 12)
        let feelings = Dictionary(reviews.compactMap { review in
            profile.week(review.startDay).map { ($0, review.feeling) }
        }, uniquingKeysWith: { _, last in last })
        let reviewed = weeks.filter { feelings[$0] != nil }
        let full = reviewed.filter { WeekFeel(feeling: feelings[$0]) == .full }.count

        return VStack(alignment: .leading, spacing: 12) {
            Button { router.push(.weeklyReview) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your last 12 weeks").type(.caption, OL.muted)
                    Text(reviewed.isEmpty ? "None reviewed yet" : "\(full) felt fully lived").type(.h2)
                    Text("Review last week  ›").type(.caption, OL.green)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressStyle())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(weeks, id: \.self) { week in
                    let feel = feelings[week].map { WeekFeel(feeling: $0) }
                    Button { router.push(.weekDetail(week)) } label: {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(feel.map { [OL.line, sage, OL.green][$0.rawValue] } ?? .white)
                            .strokeBorder(feel == nil ? OL.line : .clear, lineWidth: 1)
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Week \((week + 1).grouped)")
                    .accessibilityValue(feel.map { ["Autopilot", "Okay", "Fully lived"][$0.rawValue] } ?? "Not reviewed")
                }
            }
            FlowLayout(spacing: 8) {
                key(OL.green, "Fully lived")
                key(sage, "Okay")
                key(OL.line, "Autopilot")
                key(.white, "Not reviewed")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func key(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(color)
                .strokeBorder(color == .white ? OL.muted : .clear, lineWidth: 1)
                .frame(width: 8, height: 8)
            Text(title).type(.small, OL.muted)
        }
    }

    private var nextWeeks: some View {
        let snapshot = profile.snapshot
        let current = snapshot.currentIndex
        let ahead = LifeHistory.weeks(after: current, count: 12, total: snapshot.totalWeeks)
        let upcoming = plans.compactMap { plan in
            profile.week(plan.startDay).flatMap { $0 >= current ? (week: $0, plan: plan) : nil }
        }
        let planned = Set(upcoming.map(\.week))

        return VStack(alignment: .leading, spacing: 10) {
            Text(ahead.count == 12 ? "The next 12 are still yours" : "The weeks ahead").type(.option)
            HStack(spacing: 0) {
                ForEach(ahead, id: \.self) { week in
                    if week > ahead.lowerBound { Spacer(minLength: 0) }
                    let isPlanned = planned.contains(week)
                    Button { planning = PlanTarget(week: week) } label: {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isPlanned ? OL.sun : OL.card)
                            .strokeBorder(isPlanned ? .clear : OL.line, lineWidth: 1)
                            .frame(width: 23, height: 23)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Week \((week + 1).grouped)")
                    .accessibilityValue(isPlanned ? "Planned" : "Open")
                }
            }
            if upcoming.isEmpty {
                Text("Nothing planned yet. Give one week something to remember.").type(.body, OL.muted)
            }
            ForEach(upcoming, id: \.plan.persistentModelID) { item in
                Button { planning = PlanTarget(week: item.week) } label: {
                    row(item.plan.title, when(item.week - current))
                }
                .buttonStyle(PressStyle())
            }
            if !ahead.isEmpty {
                Button { router.push(.planWeek) } label: {
                    Text("Plan a week").type(.caption, .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .softCard(radius: 14, fill: OL.ink)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(18)
        .card()
    }

    private func when(_ weeks: Int) -> String {
        switch weeks {
        case 0: "this week"
        case 1: "next week"
        case ..<104: "in \(weeks) weeks"
        default: "in \(weeks / 52) years"
        }
    }

    private func row(_ title: String, _ when: String) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3).fill(OL.sun).frame(width: 10, height: 10)
            Text(title).type(.body).frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
            Text(when).type(.caption, OL.muted)
        }
    }
}

/// A week to open the planner on.
private struct PlanTarget: Identifiable {
    let week: Int
    var id: Int { week }
}

private struct LifeAhead: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @AppStorage("showWeeksLeft") private var showWeeksLeft = true
    @State private var cut = 1.0

    var body: some View {
        let snapshot = profile.snapshot
        let plan = profile.plan
        let free = TimeAllocation.segments(plan: plan, snapshot: snapshot).freeWeeks
        // Whole half hours, so the slider always lands on its ends.
        let most = (plan.mostPhoneHours * 2).rounded(.up) / 2
        let hours = min(cut, most)
        VStack(alignment: .leading, spacing: 12) {
            if showWeeksLeft {
                Text("At \(profile.lifespanYears), you still have").type(.body, OL.sub)
                HStack(spacing: 10) {
                    stat(max(0, profile.lifespanYears - snapshot.currentIndex / LifeSnapshot.columns), "summers")
                    stat(snapshot.weeksLeft, "weekends")
                }
            }
            Button { router.push(.howSpent) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Free weeks ahead").type(.caption, OL.line)
                    if showWeeksLeft {
                        Text(free.grouped).type(.hero, .white)
                    } else {
                        Text("See how it’s spent  ›").type(.h2, .white)
                    }
                    Text("Time that isn’t sleep, work or the phone").type(.small, OL.line)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard(radius: 22, fill: OL.ink)
            }
            .buttonStyle(PressStyle())
            VStack(alignment: .leading, spacing: 10) {
                if most > 0 {
                    Text("What if you cut \(duration(hours)) of phone?").type(.option, OL.green)
                    Text("+\(plan.freeWeeksGained(cuttingPhone: hours, snapshot: snapshot).grouped) free weeks")
                        .type(.h2, OL.green)
                    OLSlider(value: $cut, range: 0...most, step: 0.5, color: OL.green, label: "Hours of phone to cut")
                } else {
                    Text("No phone time in your typical day").type(.option, OL.green)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(radius: 20, fill: OL.greenTint)
        }
    }

    private func duration(_ hours: Double) -> String {
        hours == 1 ? "1 hour" : "\(hours.formatted()) hours"
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.grouped).type(.title)
            Text(label).type(.caption, OL.muted)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 20)
    }
}

struct HowSpentView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @AppStorage("showWeeksLeft") private var showWeeksLeft = true

    var body: some View {
        let snapshot = profile.snapshot
        let segments = TimeAllocation.segments(plan: profile.plan, snapshot: snapshot)
        let free = profile.freeWeeks
        func weeks(_ categories: LifeCategory...) -> Int {
            segments.filter { categories.contains($0.category) }.reduce(0) { $0 + $1.weeks }
        }
        let total = max(1, segments.reduce(0) { $0 + $1.weeks })

        return Screen(photo: "BgKeepsakes", spacing: 12) {
            Button { router.back() } label: { Text("‹  How it’s spent").type(.title) }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back")
                .frame(height: 36)
            Text(showWeeksLeft ? "\(free.now.grouped) free weeks. Grow them to \((free.now + free.gain).grouped)."
                 : "An hour less of phone a day grows your free time.")
                .type(.body, Color(hex: 0x1A5233))
            WeekDots(total: snapshot.totalWeeks, width: 190) { index in
                if index == snapshot.currentIndex { return OL.ink }
                if index < snapshot.currentIndex { return .black.opacity(0.1) }
                if index >= snapshot.totalWeeks - free.now { return OL.sun }
                if index >= snapshot.totalWeeks - free.now - free.gain { return OL.coral }
                return OL.ink.opacity(0.22)
            }
            .frame(maxWidth: .infinity)
            .card(shadow: 0)
            .accessibilityHidden(true)
            VStack(spacing: 8) {
                row("Sleep and work", weeks(.sleep, .work), total, OL.ink)
                row("Phone", weeks(.phone), total, OL.coral)
                row("Commute and eating", weeks(.commute, .eating), total, Color(hex: 0x9CBBA7))
                row("Free", weeks(.free), total, OL.sun)
            }
            .padding(17)
            .card(border: true)
        } footer: {
            TabBar()
        }
    }

    private func row(_ title: String, _ weeks: Int, _ total: Int, _ color: Color) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title).type(.caption)
                Spacer()
                Text(showWeeksLeft ? "\(weeks.grouped) weeks"
                     : (Double(weeks) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                    .type(.caption, OL.muted)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(OL.line)
                    Capsule().fill(color).frame(width: proxy.size.width * CGFloat(weeks) / CGFloat(total))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One week: its days, what was planned, how it felt, a note and the moments in it.
struct WeekView: View {
    let profile: UserProfile
    @State var index: Int

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query(sort: \WeekEntry.startDay) private var entries: [WeekEntry]
    @Query(sort: \Moment.date) private var moments: [Moment]
    @Query private var plans: [PlannedWeek]
    @Query(sort: \WeekReview.startDay) private var reviews: [WeekReview]
    @State private var note = ""
    /// The note as last read or written, so an untouched field never overwrites a newer one.
    @State private var stored = ""
    @State private var sheet: Sheet?
    @State private var saveFailed = false

    private enum Sheet: String, Identifiable {
        case plan, review
        var id: String { rawValue }
    }

    private var range: DateInterval { LifeMath.dateRange(week: index, birthdate: profile.birthdate) }
    private var entry: WeekEntry? { entries.first { profile.week($0.startDay) == index } }

    var body: some View {
        let snapshot = profile.snapshot
        let current = snapshot.currentIndex
        let plan = plans.first { profile.week($0.startDay) == index }
        let review = reviews.first { profile.week($0.startDay) == index }
        let week = range
        let logged = moments.filter { $0.date >= week.start && $0.date < week.end }

        Screen(photo: "BgJournal") {
            HStack {
                CloseButton { router.back() }
                Spacer()
                HStack(spacing: 6) {
                    CloseButton(icon: "left") { move(-1) }.disabled(index == 0).accessibilityLabel("Previous week")
                    CloseButton(icon: "right") { move(1) }.disabled(index >= snapshot.totalWeeks - 1)
                        .accessibilityLabel("Next week")
                }
            }
            .overlay { Text("Week \((index + 1).grouped)").type(.option) }
            Text(index == current ? "This week" : index < current ? "A week you lived" : "A week ahead")
                .type(.title)
            Text("\(weekDates(index, birthdate: profile.birthdate)) · age \(age)").type(.body, OL.sub)
            days
            if let plan {
                Button { open(.plan) } label: {
                    card("Planned", plan.title, plan.grows, tappable: index >= current)
                }
                .buttonStyle(PressStyle())
                .disabled(index < current)
            }
            if index < current {
                Button { open(.review) } label: {
                    card("How it felt", review.map { feelTitle($0.feeling) } ?? "Not reviewed yet",
                         review?.tags ?? [], tappable: true)
                }
                .buttonStyle(PressStyle())
            }
            if index <= current {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What was this one for?").type(.option)
                    TextField("One honest line.", text: $note, axis: .vertical)
                        .font(.system(size: TextStyle.body.size))
                        .foregroundStyle(OL.muted)
                        .tint(OL.green)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: 18)
                Text("Moments").type(.h2)
                if logged.isEmpty {
                    Text(index == current ? "Nothing logged yet this week." : "Nothing was logged this week.")
                        .type(.body, OL.muted)
                }
                ForEach(logged) { moment in
                    MomentRow(icon: moment.kind.icon, title: moment.title,
                              detail: moment.date.formatted(.dateTime.weekday(.wide).hour().minute()))
                }
                if index == current {
                    Button { router.loggingMoment = true } label: {
                        Text("+  Log a moment").type(.option, OL.green)
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .softCard(fill: OL.greenTint)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        } footer: {
            ButtonFooter {
                if index > current {
                    PrimaryButton(plan == nil ? "Plan this week" : "Edit plan") { open(.plan) }
                } else {
                    PrimaryButton("Save") { if store() { router.back() } }
                }
            }
        }
        .onAppear(perform: load)
        .onDisappear { _ = store() }
        .sheet(item: $sheet, onDismiss: load) { sheet in
            switch sheet {
            case .plan:
                PlanWeekView(profile: profile, week: index) { self.sheet = nil }.environment(router)
            case .review:
                WeeklyReviewView(profile: profile, week: index) { self.sheet = nil }.environment(router)
            }
        }
        .alert("Couldn't save your note.", isPresented: $saveFailed) {}
    }

    private func card(_ label: String, _ title: String, _ tags: [String], tappable: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).type(.caption, OL.muted)
            Text(title).type(.option).multilineTextAlignment(.leading)
            if !tags.isEmpty { Text(tags.joined(separator: " · ")).type(.small, OL.muted) }
            if tappable { Text("Edit  ›").type(.caption, OL.green) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 18)
    }

    private func feelTitle(_ feeling: Int) -> String {
        let name = switch WeekFeel(feeling: feeling) {
        case .full: "Fully lived"
        case .okay: "Okay"
        case .autopilot: "Autopilot"
        }
        return "\(name) · \(feeling) of 5"
    }

    /// A grid row is one year of age, as in Chapters and Ahead.
    private var age: Int { index / LifeSnapshot.columns }

    private var days: some View {
        HStack(spacing: 0) {
            ForEach(0..<7) { offset in
                if offset > 0 { Spacer(minLength: 0) }
                let date = Calendar.current.date(byAdding: .day, value: offset, to: range.start) ?? range.start
                let today = Calendar.current.isDateInToday(date)
                let past = date < Calendar.current.startOfDay(for: Date())
                VStack(spacing: 6) {
                    Text(date.formatted(.dateTime.weekday(.narrow))).type(.small, OL.muted)
                    Text(date.formatted(.dateTime.day()))
                        .type(.caption, past || today ? .white : OL.muted)
                        .frame(width: 30, height: 30)
                        .background(today ? OL.ink : past ? OL.green : .white, in: Circle())
                }
                .frame(width: 30)
            }
        }
        .padding(14)
        .softCard()
    }

    private func open(_ next: Sheet) {
        if store() { sheet = next }
    }

    private func load() {
        stored = entry?.note ?? ""
        note = stored
    }

    private func move(_ delta: Int) {
        guard store() else { return }
        index += delta
        load()
    }

    /// Writes the note for the week on screen. An emptied note removes the entry.
    private func store() -> Bool {
        guard note != stored else { return true }
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let entry {
            if text.isEmpty { context.delete(entry) }
            else if entry.note != text { entry.note = text }
        } else if !text.isEmpty {
            context.insert(WeekEntry(startDay: profile.startKey(week: index), note: text))
        }
        guard context.saved() else {
            saveFailed = true
            return false
        }
        stored = note
        return true
    }
}

struct WeeklyReviewView: View {
    let profile: UserProfile
    private let week: Int?
    private let onClose: (() -> Void)?

    /// Reviews last week unless another is given.
    init(profile: UserProfile, week: Int? = nil, onClose: (() -> Void)? = nil) {
        self.profile = profile
        self.week = week
        self.onClose = onClose
    }

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query(sort: \WeekEntry.startDay) private var entries: [WeekEntry]
    @Query(sort: \WeekReview.startDay) private var reviews: [WeekReview]
    @State private var grew: Set<String> = []
    @State private var note = ""
    /// 0 until one is picked.
    @State private var feeling = 0
    @State private var loaded = false
    @State private var saveFailed = false

    private let tags = ["People", "Health", "Making things", "Learning", "Rest", "Work", "Outdoors"]

    var body: some View {
        let current = profile.snapshot.currentIndex
        let reviewed = week ?? current - 1
        Screen(photo: "BgJournal") {
            CloseButton { close() }
            if reviewed < 0 {
                Text("No finished week yet").type(.title)
                Text("Your first review opens once this week is over.").type(.body, OL.sub)
            } else {
                form(reviewed)
            }
        } footer: {
            if reviewed >= 0 {
                ButtonFooter {
                    PrimaryButton("Save this week", fill: feeling == 0 ? OL.line : OL.ink,
                                  color: feeling == 0 ? OL.muted : .white) { save(week: reviewed) }
                        .disabled(feeling == 0)
                        .accessibilityHint(feeling == 0 ? "Pick how it felt first" : "")
                }
            }
        }
        .onAppear { load(week: reviewed) }
        .alert("Couldn't save your review.", isPresented: $saveFailed) {}
    }

    @ViewBuilder
    private func form(_ reviewed: Int) -> some View {
        Text("Week \((reviewed + 1).grouped) is complete").type(.caption, OL.green)
        Text("What was this one for?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
        Text("One honest line. You will see it every time you tap that square.").type(.body, OL.sub)
        Chips(options: tags, selection: $grew)
        TextField("One honest line.", text: $note, axis: .vertical)
            .font(.system(size: TextStyle.body.size))
            .foregroundStyle(OL.ink)
            .tint(OL.green)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .softCard()
        Text("How did it feel to live it?").type(.option)
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { value in
                if value > 1 { Spacer(minLength: 0) }
                Button { feeling = value } label: {
                    Text("\(value)").type(.option, feeling == value ? .white : OL.muted)
                        .frame(width: 52, height: 52)
                        .background(feeling == value ? OL.green : OL.card, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(feeling == value ? .isSelected : [])
            }
        }
        HStack {
            Text("Autopilot").type(.small, OL.sub)
            Spacer()
            Text("Fully awake").type(.small, OL.sub)
        }
    }

    private func close() {
        if let onClose { onClose() } else { router.back() }
    }

    private func load(week: Int) {
        guard !loaded else { return }
        loaded = true
        note = entries.first { profile.week($0.startDay) == week }?.note ?? ""
        if let review = reviews.first(where: { profile.week($0.startDay) == week }) {
            feeling = review.feeling
            grew = Set(review.tags)
        }
    }

    private func save(week: Int) {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let entry = entries.first(where: { profile.week($0.startDay) == week }) {
            if text.isEmpty { context.delete(entry) } else { entry.note = text }
        } else if !text.isEmpty {
            context.insert(WeekEntry(startDay: profile.startKey(week: week), note: text))
        }
        let chosen = tags.filter(grew.contains)
        if let review = reviews.first(where: { profile.week($0.startDay) == week }) {
            review.feeling = feeling
            review.tags = chosen
        } else {
            context.insert(WeekReview(startDay: profile.startKey(week: week), feeling: feeling, tags: chosen))
        }
        if context.saved() { close() } else { saveFailed = true }
    }
}

struct ChaptersView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @Query(sort: \LifeChapter.startDay) private var chapters: [LifeChapter]
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable {
        case add, edit(LifeChapter), milestone(Int)

        var id: AnyHashable {
            switch self {
            case .add: "add"
            case .edit(let chapter): chapter.persistentModelID
            case .milestone: "milestone"
            }
        }
    }

    var body: some View {
        let snapshot = profile.snapshot
        let lived = snapshot.livedCells
        let starts = chapters.map { LifeHistory.startWeek(dayKey: $0.startDay, birthdate: profile.birthdate) }
        let weeks = LifeHistory.chapterWeeks(starts: starts, lived: lived)
        let next = LifeHistory.weeks(after: snapshot.currentIndex, count: 1, total: snapshot.totalWeeks).first

        Screen(photo: "BgKeepsakes") {
            HStack {
                Text("Chapters").type(.title)
                Spacer()
                Button { sheet = .add } label: {
                    IconCircle(icon: "flag", diameter: 36, iconSize: 18, fill: OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Add a chapter")
            }
            Text("Your \(lived.grouped) weeks, by the seasons you lived them").type(.body, OL.sub)
            bar(weeks: weeks, before: min(lived, starts.first ?? lived), lived: lived)
            if chapters.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No chapters yet").type(.option)
                    Text("Name a season of your life, like childhood, a city or a job, and say when it began. It runs until the next one starts.")
                        .type(.body, OL.muted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: 18)
            }
            ForEach(Array(chapters.enumerated()), id: \.element.persistentModelID) { index, chapter in
                Button { sheet = .edit(chapter) } label: {
                    row(chapter, detail: detail(index, starts: starts), weeks: weeks[index])
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Edits this chapter")
            }
            action(chapters.isEmpty ? "+  Add your first chapter" : "+  Add a chapter") { sheet = .add }
            if let next {
                action("+  Pin a milestone ahead") { sheet = .milestone(next) }
            }
        } footer: {
            TabBar()
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .add: ChapterEditor(profile: profile, chapter: nil, nextColor: chapters.count, isFirst: chapters.isEmpty)
            case .edit(let chapter): ChapterEditor(profile: profile, chapter: chapter, nextColor: 0, isFirst: chapters.isEmpty)
            case .milestone:
                PlanWeekView(profile: profile) { self.sheet = nil }.environment(router)
            }
        }
    }

    /// Lived weeks split by chapter. Weeks before the first chapter stay grey.
    private func bar(weeks: [Int], before: Int, lived: Int) -> some View {
        let parts = [(OL.line, before)] + zip(chapters, weeks).map { (chapterColor($0.colorIndex), $1) }
        let visible = parts.filter { $0.1 > 0 }
        return GeometryReader { proxy in
            let width = max(0, proxy.size.width - 2 * CGFloat(max(0, visible.count - 1)))
            HStack(spacing: 2) {
                ForEach(visible.indices, id: \.self) { index in
                    Rectangle().fill(visible[index].0)
                        .frame(width: width * CGFloat(visible[index].1) / CGFloat(max(1, lived)))
                }
            }
        }
        .frame(height: 16)
        .background(OL.line.opacity(visible.isEmpty ? 1 : 0))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }

    private func detail(_ index: Int, starts: [Int]) -> String {
        let from = starts[index] / LifeSnapshot.columns
        let ages = index + 1 < starts.count
            ? "Ages \(from) – \(starts[index + 1] / LifeSnapshot.columns)"
            : "Age \(from) – today"
        let detail = chapters[index].detail
        return detail.isEmpty ? ages : "\(ages) · \(detail)"
    }

    private func row(_ chapter: LifeChapter, detail: String, weeks: Int) -> some View {
        HStack(spacing: 14) {
            Capsule().fill(chapterColor(chapter.colorIndex)).frame(width: 5, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(chapter.name).type(.option)
                Text(detail).type(.small, OL.muted)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(weeks.grouped) weeks").type(.caption, OL.muted)
        }
        .padding(16)
        .card(radius: 18)
    }

    private func action(_ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).type(.option, OL.green)
                .frame(maxWidth: .infinity)
                .padding(16)
                .softCard(fill: OL.greenTint)
        }
        .buttonStyle(PressStyle())
    }
}

/// Adds or edits one chapter.
private struct ChapterEditor: View {
    let profile: UserProfile
    let chapter: LifeChapter?
    let nextColor: Int
    /// The first chapter starts at birth; later ones start today until changed.
    var isFirst = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var detail = ""
    @State private var start = Date()
    @State private var color = 0
    @State private var loaded = false
    @State private var confirmingDelete = false
    @State private var saveFailed = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Screen(photo: "BgKeepsakes") {
            CloseButton { dismiss() }
            Text(chapter == nil ? "A new chapter" : "Edit chapter").type(.title)
            TextField("Name, like School years", text: $name)
                .font(.system(size: TextStyle.option.size, weight: .semibold))
                .foregroundStyle(OL.ink)
                .tint(OL.green)
                .padding(18)
                .softCard()
            TextField("A line about it (optional)", text: $detail)
                .font(.system(size: TextStyle.body.size))
                .foregroundStyle(OL.ink)
                .tint(OL.green)
                .padding(18)
                .softCard()
            DatePicker(selection: $start, in: Calendar.current.startOfDay(for: profile.birthdate)...Date(),
                       displayedComponents: .date) {
                Text("It began").type(.option)
            }
            .tint(OL.green)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .softCard()
            Text("Color").type(.caption, OL.sub)
            HStack(spacing: 12) {
                ForEach(chapterColors.indices, id: \.self) { index in
                    Button { color = index } label: {
                        Circle().fill(chapterColors[index])
                            .frame(width: 36, height: 36)
                            .padding(4)
                            .overlay { Circle().strokeBorder(color == index ? OL.ink : .clear, lineWidth: 2) }
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Color \(index + 1)")
                    .accessibilityAddTraits(color == index ? .isSelected : [])
                }
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("Save chapter", fill: trimmedName.isEmpty ? OL.line : OL.ink,
                              color: trimmedName.isEmpty ? OL.muted : .white) { save() }
                    .disabled(trimmedName.isEmpty)
                if chapter != nil {
                    Button { confirmingDelete = true } label: {
                        Text("Delete chapter").type(.caption, OL.coral).padding(.vertical, 4)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .onAppear(perform: load)
        .confirmationDialog("Delete this chapter?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { delete() }
        }
        .alert("Couldn't save the chapter.", isPresented: $saveFailed) {}
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let chapter else {
            color = nextColor % chapterColors.count
            if isFirst { start = Calendar.current.startOfDay(for: profile.birthdate) }
            return
        }
        name = chapter.name
        detail = chapter.detail
        color = chapter.colorIndex
        start = LifeHistory.date(dayKey: chapter.startDay) ?? start
    }

    private func save() {
        let line = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        if let chapter {
            chapter.name = trimmedName
            chapter.detail = line
            chapter.startDay = LifeMath.dayKey(start)
            chapter.colorIndex = color
        } else {
            context.insert(LifeChapter(startDay: LifeMath.dayKey(start), name: trimmedName, detail: line,
                                       colorIndex: color))
        }
        if context.saved() { dismiss() } else { saveFailed = true }
    }

    private func delete() {
        guard let chapter else { return }
        context.delete(chapter)
        if context.saved() { dismiss() } else { saveFailed = true }
    }
}

struct PlanWeekView: View {
    let profile: UserProfile
    private let initialWeek: Int?
    private let onClose: (() -> Void)?

    /// Opens on `week`, or on the next week with nothing planned.
    init(profile: UserProfile, week: Int? = nil, onClose: (() -> Void)? = nil) {
        self.profile = profile
        self.initialWeek = week
        self.onClose = onClose
    }

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var plans: [PlannedWeek]
    @State private var selected: Int?
    @State private var title = ""
    @State private var grows: Set<String> = []
    /// Whether the fields show a saved plan.
    @State private var showingPlan = false
    @State private var saveFailed = false
    @State private var canNotify = false

    private let options = ["People", "Health", "Outdoors", "Making things", "Learning", "Rest"]
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let snapshot = profile.snapshot
        // This week can still be planned or changed.
        let ahead = snapshot.currentIndex..<snapshot.totalWeeks
        Screen(photo: "BgSuitcase") {
            Button { close() } label: {
                Text("×").type(.caption)
                    .frame(width: 36, height: 36)
                    .background(OL.card, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Close")
            if let index = selected {
                form(index, ahead: ahead)
            } else if ahead.isEmpty {
                Text("No weeks left to plan").type(.title)
                Text("You can change the age you plan to live to in Settings.").type(.body, OL.sub)
            }
        } footer: {
            if let index = selected {
                ButtonFooter {
                    PrimaryButton(showingPlan ? "Save changes" : "Put it in that week",
                                  fill: trimmedTitle.isEmpty ? OL.line : OL.ink,
                                  color: trimmedTitle.isEmpty ? OL.muted : .white) { save(week: index) }
                        .disabled(trimmedTitle.isEmpty)
                    if showingPlan {
                        Button { delete(week: index) } label: {
                            Text("Remove this plan").type(.caption, OL.coral).padding(.vertical, 4)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
        .onAppear {
            guard selected == nil else { return }
            let planned = Set(plans.compactMap { profile.week($0.startDay) })
            let week = initialWeek
                ?? LifeHistory.nextOpenWeek(after: snapshot.currentIndex, total: snapshot.totalWeeks, planned: planned)
            if let week, ahead.contains(week) { show(week) }
        }
        .task {
            let status = await Reminders.authorizationStatus()
            canNotify = status == .authorized || status == .provisional || status == .ephemeral
        }
        .alert("Couldn't save your plan.", isPresented: $saveFailed) {}
    }

    @ViewBuilder
    private func form(_ index: Int, ahead: Range<Int>) -> some View {
        Text("What goes in this week?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
        HStack(spacing: 8) {
            CloseButton(icon: "left") { show(index - 1) }.disabled(index <= ahead.lowerBound)
                .accessibilityLabel("Earlier week")
            Text("Week \((index + 1).grouped) · \(weekDates(index, birthdate: profile.birthdate))")
                .type(.body, OL.sub)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            CloseButton(icon: "right") { show(index + 1) }.disabled(index >= ahead.upperBound - 1)
                .accessibilityLabel("Later week")
        }
        DatePicker(selection: date(ahead: ahead), in: bounds(ahead), displayedComponents: .date) {
            Text("Jump to a date").type(.caption, OL.sub)
        }
        .tint(OL.green)
        TextField("A trip, a visit, a first", text: $title)
            .font(.system(size: TextStyle.option.size, weight: .semibold))
            .foregroundStyle(OL.ink)
            .tint(OL.green)
            .padding(18)
            .softCard()
        Text("It grows").type(.caption, OL.sub)
        Chips(options: options, selection: $grows)
        VStack(alignment: .leading, spacing: 4) {
            Text("One plan makes a week stand out").type(.option, OL.green)
            Text(canNotify && nudgeIsAhead(index) ? "You’ll get a nudge the Sunday before." : "It shows up on your Life tab until then.")
                .type(.caption, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(fill: OL.greenTint)
    }

    private func nudgeIsAhead(_ week: Int) -> Bool {
        let fire = ReminderPlan.nudgeDate(startDay: profile.startKey(week: week), birthdate: profile.birthdate)
        return fire.map { $0 > Date() } ?? false
    }

    private func bounds(_ ahead: Range<Int>) -> ClosedRange<Date> {
        let first = LifeMath.dateRange(week: ahead.lowerBound, birthdate: profile.birthdate).start
        let end = LifeMath.dateRange(week: ahead.upperBound - 1, birthdate: profile.birthdate).end
        return first...end.addingTimeInterval(-43_200)
    }

    /// The first day of the chosen week, or the week holding a picked date.
    private func date(ahead: Range<Int>) -> Binding<Date> {
        Binding {
            LifeMath.dateRange(week: selected ?? ahead.lowerBound, birthdate: profile.birthdate).start
        } set: { date in
            let week = LifeMath.weeksLived(birthdate: profile.birthdate, now: date)
            if ahead.contains(week), week != selected { show(week) }
        }
    }

    /// Moves to a week. A new draft carries over, but another week's saved plan does not.
    private func show(_ week: Int) {
        selected = week
        if let plan = plans.first(where: { profile.week($0.startDay) == week }) {
            title = plan.title
            grows = Set(plan.grows)
            showingPlan = true
        } else if showingPlan {
            title = ""
            grows = []
            showingPlan = false
        }
    }

    private func close() {
        if let onClose { onClose() } else { router.back() }
    }

    private func save(week: Int) {
        let chosen = options.filter(grows.contains)
        if let plan = plans.first(where: { profile.week($0.startDay) == week }) {
            plan.title = trimmedTitle
            plan.grows = chosen
        } else {
            context.insert(PlannedWeek(startDay: profile.startKey(week: week), title: trimmedTitle, grows: chosen))
        }
        finish()
    }

    private func delete(week: Int) {
        for plan in plans where profile.week(plan.startDay) == week { context.delete(plan) }
        finish()
    }

    private func finish() {
        guard context.saved() else {
            saveFailed = true
            return
        }
        Reminders.refresh(context: context)
        close()
    }
}

/// Wrapping pill toggles.
struct Chips: View {
    let options: [String]
    @Binding var selection: Set<String>

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let selected = selection.contains(option)
                Button { selection.formSymmetricDifference([option]) } label: {
                    Text(option).type(.caption, selected ? .white : OL.ink)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .softCard(radius: 19, fill: selected ? OL.ink : OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/// Lays children left to right and wraps to the next line.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = frames(in: width, subviews)
        return CGSize(width: proposal.width ?? frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(in: bounds.width, subviews)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(in width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        return subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            let frame = CGRect(origin: origin, size: size)
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            return frame
        }
    }
}
