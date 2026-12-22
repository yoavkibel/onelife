import SwiftUI
import SwiftData

// Placeholder content from Figma. Pauses, moments and time taken back have no model yet.

struct TodayView: View {
    @Environment(Router.self) private var router
    @Query private var results: [ChallengeResult]

    private var stats: MorningStats { MorningStats(results: results) }

    var body: some View {
        Screen(photo: "BgToday", spacing: 12) {
            HStack {
                Text("onelife").type(.title)
                Spacer()
                Button { router.push(.morningsWon) } label: {
                    HStack(spacing: 6) {
                        Icon("sun", 16, OL.green)
                        Text("\(stats.streak)").type(.option)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .softCard(radius: 19)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(stats.streak) day streak")
            }
            WeekStrip(stats: stats)
            hero
            HStack(spacing: 10) {
                stat("3", "chose life", 0.72, OL.coral, "pause") { router.push(.weeklyRecap) }
                stat("4", "pauses", 0.5, OL.ink, "check")
                stat("1h", "daily goal", 0.78, OL.sun, "sun") { router.push(.growMore) }
            }
            Text("Your moments today").type(.h2)
            MomentRow(icon: "msg", title: "Texted Maya instead", detail: "Chose a friend over Instagram", time: "12:40")
            MomentRow(icon: "sun", title: "Morning win done", detail: "Mental math · 1m 12s", time: "7:03")
        } footer: {
            TabBar()
        }
    }

    private var hero: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("47m").type(.hero)
                Text("taken back today").type(.body, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Ring(progress: 0.78, diameter: 96) { Icon("clock", 32.6) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .card(border: true, shadow: 0.05)
    }

    private func stat(_ value: String, _ label: String, _ progress: Double, _ color: Color, _ icon: String,
                      action: (() -> Void)? = nil) -> some View {
        Button { action?() } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(value).type(.h2)
                Text(label).type(.caption, OL.muted)
                Ring(progress: progress, color: color, diameter: 56) { Icon(icon, 19) }
                    .frame(maxWidth: .infinity)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(border: true, shadow: 0.05)
        }
        .buttonStyle(PressStyle())
        .allowsHitTesting(action != nil)
    }
}

/// The last seven days, with a ring per morning.
private struct WeekStrip: View {
    let stats: MorningStats

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7) { index in
                if index > 0 { Spacer(minLength: 0) }
                day(Calendar.current.date(byAdding: .day, value: index - 6, to: stats.now) ?? stats.now,
                    today: index == 6)
            }
        }
    }

    private func day(_ date: Date, today: Bool) -> some View {
        let missed = !today && !stats.won(date)
        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.narrow))).type(.small, today ? OL.muted : OL.sub)
            Text(date.formatted(.dateTime.day()))
                .type(.caption)
                .frame(width: 32, height: 32)
                .background(.white, in: Circle())
                .overlay {
                    Circle().strokeBorder(missed ? OL.line : today && !stats.won(date) ? OL.ink : OL.green,
                                          style: StrokeStyle(lineWidth: 2, dash: missed ? [3, 3] : []))
                }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 6)
        .softCard(radius: 14, fill: today ? OL.card : .clear)
        .accessibilityElement(children: .combine)
        .accessibilityValue(missed ? "Missed" : today ? "Today" : "Done")
    }
}

/// A moment the user chose, as a grey row.
struct MomentRow: View {
    let icon: String
    let title: String
    let detail: String
    var time: String?

    var body: some View {
        HStack(spacing: 12) {
            IconCircle(icon: icon, diameter: time == nil ? 36 : 40, iconSize: time == nil ? 18 : 20)
            VStack(alignment: .leading, spacing: time == nil ? 2 : 1) {
                Text(title).type(.option)
                Text(detail).type(time == nil ? .small : .caption, OL.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let time { Text(time).type(.caption, OL.muted) }
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.vertical, time == nil ? 12 : 10)
        .softCard()
    }
}

struct WeeklyRecapView: View {
    /// Per day, bottom-aligned: true is a pause where the user chose life.
    private let days: [(String, [Bool])] = [
        ("M", [false, false, true, true]), ("T", [false, true, true, true]), ("W", [false, false, true]),
        ("T", [false, true, true, true]), ("F", [false, true, true]), ("S", [true, true, true, true]),
        ("S", [true, true, true, true]),
    ]

    var body: some View {
        Screen(photo: "BgToday") {
            Text("Your week").type(.title)
            Text("Week 1,565 · Dec 14 – 20").type(.body, OL.sub)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .bottom, spacing: 10) {
                    Text("19").type(.hero)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("times you chose life").type(.option)
                        Text("out of 26 pauses").type(.caption, OL.muted)
                    }
                    .padding(.bottom, 14)
                }
                chart
                HStack(spacing: 6) {
                    legend(OL.green, "Chose life")
                    legend(OL.line, "Opened anyway")
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            HStack(spacing: 10) {
                stat("+4", "more than last week", OL.green)
                stat("Sat", "your strongest day", OL.ink)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Wednesdays are your hardest").type(.option, OL.green)
                Text("Want a tighter limit on that day?").type(.caption, OL.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(fill: OL.greenTint)
        } footer: {
            TabBar()
        }
    }

    private var chart: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(days.indices, id: \.self) { index in
                if index > 0 { Spacer(minLength: 0) }
                VStack(spacing: 4) {
                    ForEach(days[index].1.indices, id: \.self) { dot in
                        Circle().fill(days[index].1[dot] ? OL.green : OL.line).frame(width: 18, height: 18)
                    }
                    Text(days[index].0).type(.small, OL.muted)
                }
            }
        }
        .frame(height: 150, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pauses per day")
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).type(.small, OL.muted)
        }
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).type(.h2, color)
            Text(label).type(.small, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard()
    }
}

struct GrowMoreView: View {
    @State private var stepDone = false

    var body: some View {
        Screen(photo: "BgToday") {
            HStack {
                Text("Grow more of").type(.title)
                Spacer()
                IconCircle(icon: "plus", diameter: 36, iconSize: 18, fill: OL.card)
            }
            Text("The things you said matter. This week:").type(.body, OL.sub)
            goal("chat", "Time with people", "Call Mum on Sunday", 2, 3, OL.coral)
            goal("walk", "Health", "Walk before work", 4, 5, OL.green)
            goal("book", "Making things", "30 minutes at the desk", 1, 4, OL.sun)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("One small step for today").type(.small, OL.muted)
                    Text("Text Sam about Saturday").type(.option)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button { stepDone.toggle() } label: {
                    IconCircle(icon: "check", diameter: 36, iconSize: 18,
                               fill: stepDone ? OL.green : OL.ink, color: .white)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Mark as done")
            }
            .padding(16)
            .softCard()
        } footer: {
            TabBar()
        }
    }

    private func goal(_ icon: String, _ title: String, _ detail: String, _ done: Int, _ total: Int,
                      _ color: Color) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                IconCircle(icon: icon, diameter: 42, iconSize: 21, fill: OL.card)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).type(.option)
                    Text(detail).type(.caption, OL.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(done) / \(total)").type(.h2)
            }
            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { Capsule().fill($0 < done ? color : OL.line).frame(height: 8) }
            }
        }
        .padding(18)
        .card()
    }
}

struct MorningsWonView: View {
    @Query private var results: [ChallengeResult]

    var body: some View {
        let stats = MorningStats(results: results)
        let month = stats.thisMonth
        let average = month.isEmpty ? nil : month.map(\.durationSeconds).reduce(0, +) / Double(month.count)
        Screen(photo: "BgToday", spacing: 12) {
            Text("Mornings won").type(.title)
            Text("\(stats.streak) day streak · best so far \(stats.best)").type(.body, OL.sub)
            MonthCard(stats: stats)
            HStack(spacing: 10) {
                stat("\(month.count)", "mornings in \(stats.now.formatted(.dateTime.month(.wide)))")
                stat(average.map(MorningStats.duration) ?? "–", "average to get up")
            }
        } footer: {
            TabBar()
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).type(.h2)
            Text(label).type(.small, OL.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 18)
    }
}

struct LogMomentView: View {
    @Environment(Router.self) private var router
    @State private var choice = 0

    private let choices = [
        ("chat", "Reached out", "A call, a text, a visit"), ("walk", "Moved", "A walk, a run, the gym"),
        ("book", "Learned or made", "Read, practiced, built"), ("sun", "Got outside", "Daylight and fresh air"),
        ("pause", "Truly rested", "On purpose, no scrolling"),
    ]

    var body: some View {
        Screen(photo: "BgToday") {
            CloseButton { router.loggingMoment = false }
            Text("What did you just choose?").type(.title)
            Text("Small moments count. They fill in your week.").type(.body, OL.sub)
            ForEach(choices.indices, id: \.self) { index in
                let selected = choice == index
                Button { choice = index } label: {
                    HStack(spacing: 14) {
                        IconCircle(icon: choices[index].0)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(choices[index].1).type(.option, selected ? .white : OL.ink)
                            Text(choices[index].2).type(.small, selected ? OL.line : OL.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .softCard(fill: selected ? OL.ink : OL.card)
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        } footer: {
            ButtonFooter { PrimaryButton("Add to this week") { router.loggingMoment = false } }
        }
    }
}

/// The round grey X at the top of a sheet-like screen.
struct CloseButton: View {
    var icon = "x"
    var action: () -> Void

    var body: some View {
        Button(action: action) { IconCircle(icon: icon, diameter: 36, iconSize: 18, fill: OL.card) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(icon == "x" ? "Close" : "Back")
    }
}
