import SwiftUI
import SwiftData

/// The seasons of a life so far. Placeholder boundaries: there is no model for chapters yet.
private struct Chapter: Identifiable {
    let name: String
    let fromAge: Int
    let detail: String
    let color: Color
    var id: String { name }

    static let all = [
        Chapter(name: "Childhood", fromAge: 0, detail: "Ages 0 – 12 · home in the hills", color: Color(hex: 0x9CBBA7)),
        Chapter(name: "School years", fromAge: 12, detail: "Ages 12 – 22 · school, then college", color: OL.sun),
        Chapter(name: "First city", fromAge: 22, detail: "Ages 22 – 26 · new job, small flat", color: OL.coral),
        Chapter(name: "Now", fromAge: 26, detail: "Age 26 – today · building something", color: OL.green),
    ]

    /// Completed weeks of each chapter.
    static func weeks(lived: Int) -> [Int] {
        all.indices.map { index in
            let start = min(lived, all[index].fromAge * LifeSnapshot.columns)
            let end = index + 1 < all.count ? min(lived, all[index + 1].fromAge * LifeSnapshot.columns) : lived
            return end - start
        }
    }
}

extension UserProfile {
    var snapshot: LifeSnapshot {
        LifeMath.snapshot(birthdate: birthdate, lifespanYears: lifespanYears)
    }

    /// Free weeks ahead, and how many more there would be with one hour less of phone a day.
    var freeWeeks: (now: Int, gain: Int) {
        var trimmed = plan
        func cut(_ week: inout WeekPlan) {
            week.weekday.adjust(.phone, by: -1)
            week.weekend?.adjust(.phone, by: -1)
        }
        cut(&trimmed.base)
        for index in trimmed.stages.indices { cut(&trimmed.stages[index].week) }
        let now = TimeAllocation.segments(plan: plan, snapshot: snapshot).freeWeeks
        return (now, TimeAllocation.segments(plan: trimmed, snapshot: snapshot).freeWeeks - now)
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

    var body: some View {
        let segment = router.lifeSegment
        Screen(photo: "BgLife", spacing: 12) {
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
                Text("Your weeks, colored by chapter").type(.body, OL.green)
            }
            segments
            switch segment {
            case .now: LifeNow()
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
        return VStack(spacing: 12) {
            Button { router.push(.weekDetail(snapshot.currentIndex)) } label: {
                WeekDots(total: snapshot.totalWeeks, width: 260) { index in
                    if index == snapshot.currentIndex { return OL.ink }
                    if index > snapshot.currentIndex { return OL.line }
                    return Chapter.all.last { index >= $0.fromAge * LifeSnapshot.columns }?.color ?? OL.line
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Week \(snapshot.currentWeekNumber.grouped) of \(snapshot.totalWeeks.grouped)")
            HStack(spacing: 6) {
                ForEach(Chapter.all) { legend($0.color, $0 .name == "School years" ? "School" : $0.name) }
                legend(OL.line, "Ahead")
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

/// The last and next twelve weeks. Placeholder ratings and plans.
private struct LifeNow: View {
    @Environment(Router.self) private var router

    private let ratings = [2, 1, 2, 2, 0, 2, 1, 2, 2, 0, 2, 2]

    var body: some View {
        VStack(spacing: 12) {
            Button { router.push(.weeklyReview) } label: { lastWeeks }
                .buttonStyle(PressStyle())
            nextWeeks
        }
    }

    private var lastWeeks: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your last 12 weeks").type(.caption, OL.muted)
            Text("8 felt fully lived").type(.h2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(ratings.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 10)
                        .fill([OL.line, Color(hex: 0x9CBBA7), OL.green][ratings[index]])
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            HStack(spacing: 6) {
                key(OL.green, "Fully lived")
                key(Color(hex: 0x9CBBA7), "Okay")
                key(OL.line, "Autopilot")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func key(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).type(.small, OL.muted)
        }
    }

    private var nextWeeks: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The next 12 are still yours").type(.option)
            HStack(spacing: 0) {
                ForEach(0..<12) { index in
                    if index > 0 { Spacer(minLength: 0) }
                    let planned = index == 2 || index == 5
                    RoundedRectangle(cornerRadius: 6)
                        .fill(planned ? OL.sun : OL.card)
                        .strokeBorder(planned ? .clear : OL.line, lineWidth: 1)
                        .frame(width: 23, height: 23)
                }
            }
            plan("Ski trip with Sam", "in 3 weeks")
            plan("Visit Grandma", "in 6 weeks")
            Button { router.push(.planWeek) } label: {
                Text("Plan a week").type(.caption, .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .softCard(radius: 14, fill: OL.ink)
            }
            .buttonStyle(PressStyle())
        }
        .padding(18)
        .card()
    }

    private func plan(_ title: String, _ when: String) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3).fill(OL.sun).frame(width: 10, height: 10)
            Text(title).type(.body).frame(maxWidth: .infinity, alignment: .leading)
            Text(when).type(.caption, OL.muted)
        }
    }
}

private struct LifeAhead: View {
    let profile: UserProfile
    @Environment(Router.self) private var router

    var body: some View {
        let snapshot = profile.snapshot
        let free = profile.freeWeeks
        VStack(alignment: .leading, spacing: 12) {
            Text("At \(profile.lifespanYears), you still have").type(.body, OL.sub)
            HStack(spacing: 10) {
                stat(max(0, profile.lifespanYears - snapshot.currentIndex / LifeSnapshot.columns), "summers")
                stat(snapshot.weeksLeft, "weekends")
            }
            Button { router.push(.howSpent) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Free weeks ahead").type(.caption, OL.line)
                    Text(free.now.grouped).type(.hero, .white)
                    Text("Time that isn’t sleep, work or the phone").type(.small, OL.line)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .softCard(radius: 22, fill: OL.ink)
            }
            .buttonStyle(PressStyle())
            VStack(alignment: .leading, spacing: 10) {
                Text("What if you cut 1 hour of phone?").type(.option, OL.green)
                Text("+\(free.gain.grouped) free weeks").type(.h2, OL.green)
                slider
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(radius: 20, fill: OL.greenTint)
        }
    }

    private var slider: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(OL.line).frame(height: 6)
            Capsule().fill(OL.green).frame(width: 78, height: 6)
            Circle().fill(.white).shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                .frame(width: 22, height: 22).offset(x: 67)
        }
        .frame(height: 22)
        .accessibilityHidden(true)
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

    var body: some View {
        let snapshot = profile.snapshot
        let segments = TimeAllocation.segments(plan: profile.plan, snapshot: snapshot)
        let free = profile.freeWeeks
        func weeks(_ categories: LifeCategory...) -> Int {
            segments.filter { categories.contains($0.category) }.reduce(0) { $0 + $1.weeks }
        }
        let total = max(1, segments.reduce(0) { $0 + $1.weeks })

        return Screen(photo: "BgLife", spacing: 12) {
            Button { router.back() } label: { Text("‹  How it’s spent").type(.title) }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back")
                .frame(height: 36)
            Text("\(free.now.grouped) free weeks. Grow them to \((free.now + free.gain).grouped).")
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
                Text("\(weeks.grouped) weeks").type(.caption, OL.muted)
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

/// One week: its days, a note, and the moments in it.
struct WeekView: View {
    let profile: UserProfile
    @State var index: Int

    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var entries: [WeekEntry]
    @State private var note = ""
    @State private var saveFailed = false

    private var range: DateInterval { LifeMath.dateRange(week: index, birthdate: profile.birthdate) }
    private var entry: WeekEntry? {
        entries.first { LifeMath.weekIndex(dayKey: $0.startDay, birthdate: profile.birthdate) == index }
    }

    var body: some View {
        let snapshot = profile.snapshot
        Screen(photo: "BgLife") {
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
            Text(index == snapshot.currentIndex ? "This week" : index < snapshot.currentIndex ? "A week you lived" : "A week ahead")
                .type(.title)
            Text("\(dates) · age \(age)").type(.body, OL.sub)
            days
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
            if index == snapshot.currentIndex {
                Text("Moments").type(.h2)
                MomentRow(icon: "chat", title: "Texted Maya instead", detail: "Monday, 12:40")
                MomentRow(icon: "walk", title: "Walked before work", detail: "Tuesday, 7:30")
            }
        } footer: {
            ButtonFooter { PrimaryButton("Save") { if store() { router.back() } } }
        }
        .onAppear { note = entry?.note ?? "" }
        .onDisappear { _ = store() }
        .alert("Couldn't save your note.", isPresented: $saveFailed) {}
    }

    /// The interval's end is the next week's first day, so show the day before it.
    private var dates: String {
        (range.start..<range.end.addingTimeInterval(-43_200))
            .formatted(.interval.month(.abbreviated).day().year())
    }

    private var age: Int {
        Calendar.current.dateComponents([.year], from: Calendar.current.startOfDay(for: profile.birthdate),
                                        to: range.start).year ?? 0
    }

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

struct WeeklyReviewView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var entries: [WeekEntry]
    @State private var grew: Set<String> = ["People", "Making things"]
    @State private var note = ""
    @State private var feeling = 4
    @State private var saveFailed = false

    var body: some View {
        let last = max(0, profile.snapshot.currentIndex - 1)
        Screen(photo: "BgLife") {
            CloseButton { router.back() }
            Text("Week \((last + 1).grouped) is complete").type(.caption, OL.green)
            Text("What was this one for?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("One honest line. You will see it every time you tap that square.").type(.body, OL.sub)
            Chips(options: ["People", "Health", "Making things", "Learning", "Rest", "Work", "Outdoors"],
                  selection: $grew)
            TextField("Finally finished the bookshelf with Dad.", text: $note, axis: .vertical)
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
                }
            }
            HStack {
                Text("Autopilot").type(.small, OL.sub)
                Spacer()
                Text("Fully awake").type(.small, OL.sub)
            }
        } footer: {
            ButtonFooter { PrimaryButton("Save this week") { save(week: last) } }
        }
        .alert("Couldn't save your note.", isPresented: $saveFailed) {}
    }

    /// Only the line is stored: there is no model yet for the tags or the rating.
    private func save(week: Int) {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            let start = LifeMath.dateRange(week: week, birthdate: profile.birthdate).start
            if let entry = entries.first(where: { LifeMath.weekIndex(dayKey: $0.startDay, birthdate: profile.birthdate) == week }) {
                entry.note = text
            } else {
                context.insert(WeekEntry(startDay: LifeMath.dayKey(start), note: text))
            }
            do { try context.save() } catch { saveFailed = true; return }
        }
        router.back()
    }
}

struct ChaptersView: View {
    let profile: UserProfile

    var body: some View {
        let lived = profile.snapshot.livedCells
        let weeks = Chapter.weeks(lived: lived)
        Screen(photo: "BgLife") {
            HStack {
                Text("Chapters").type(.title)
                Spacer()
                IconCircle(icon: "flag", diameter: 36, iconSize: 18, fill: OL.card)
            }
            Text("Your \(lived.grouped) weeks, by the seasons you lived them").type(.body, OL.sub)
            GeometryReader { proxy in
                let width = proxy.size.width - 2 * CGFloat(weeks.count - 1)
                HStack(spacing: 2) {
                    ForEach(Chapter.all.indices, id: \.self) { index in
                        Rectangle().fill(Chapter.all[index].color)
                            .frame(width: width * CGFloat(weeks[index]) / CGFloat(max(1, lived)))
                    }
                }
            }
            .frame(height: 16)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
            ForEach(Chapter.all.indices, id: \.self) { index in
                let chapter = Chapter.all[index]
                HStack(spacing: 14) {
                    Capsule().fill(chapter.color).frame(width: 5, height: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(chapter.name).type(.option)
                        Text(chapter.detail).type(.small, OL.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(weeks[index].grouped) weeks").type(.caption, OL.muted)
                }
                .padding(16)
                .card(radius: 18)
            }
            Text("+  Pin a milestone ahead").type(.option, OL.green)
                .frame(maxWidth: .infinity)
                .padding(16)
                .softCard(fill: OL.greenTint)
        } footer: {
            TabBar()
        }
    }
}

struct PlanWeekView: View {
    let profile: UserProfile
    @Environment(Router.self) private var router
    @State private var title = "Ski trip with Sam"
    @State private var grows: Set<String> = ["People", "Outdoors"]

    var body: some View {
        let index = profile.snapshot.currentIndex + 3
        let range = LifeMath.dateRange(week: index, birthdate: profile.birthdate)
        Screen(photo: "BgLife") {
            Button { router.back() } label: {
                Text("×").type(.caption)
                    .frame(width: 36, height: 36)
                    .background(OL.card, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Close")
            Text("What goes in this week?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("Week \((index + 1).grouped) · \((range.start..<range.end.addingTimeInterval(-43_200)).formatted(.interval.month(.abbreviated).day().year()))")
                .type(.body, OL.sub)
            TextField("A trip, a visit, a first", text: $title)
                .font(.system(size: TextStyle.option.size, weight: .semibold))
                .foregroundStyle(OL.ink)
                .tint(OL.green)
                .padding(18)
                .softCard()
            Text("It grows").type(.caption, OL.sub)
            Chips(options: ["People", "Health", "Outdoors", "Making things", "Learning", "Rest"], selection: $grows)
            VStack(alignment: .leading, spacing: 4) {
                Text("One plan makes a week stand out").type(.option, OL.green)
                Text("You’ll get a nudge the Sunday before.").type(.caption, OL.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(fill: OL.greenTint)
        } footer: {
            // Planned weeks are not stored yet.
            ButtonFooter { PrimaryButton("Put it in that week") { router.back() } }
        }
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
