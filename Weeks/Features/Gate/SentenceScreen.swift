import SwiftUI
import SwiftData

/// Write what today is for. It is kept as a moment.
struct SentenceScreen: View {
    let done: () -> Void
    let switchToMath: () -> Void
    let skip: () -> Void
    let close: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.isTrial) private var isTrial
    @Query(sort: \Moment.date, order: .reverse) private var moments: [Moment]
    @State private var text = ""
    @State private var finished = false
    @FocusState private var focused: Bool

    var body: some View {
        let ready = DaySentence.isEnough(text)
        Screen(photo: "BgJournal", spacing: 16) {
            MorningHeader(close: close)
            Text("What is today for?").type(.title).minimumScaleFactor(0.8).lineLimit(1)
            Text("One full sentence starts your day.").type(.body, OL.sub)
            TextField("Today I’m…", text: $text, axis: .vertical)
                .type(.option)
                .lineLimit(4...)
                .focused($focused)
                .padding(18)
                .frame(minHeight: 170, alignment: .top)
                .softCard()
                .onTapGesture { focused = true }
                .accessibilityLabel("What today is for")
            if let earlier {
                Text(Calendar.current.isDateInYesterday(earlier.date) ? "Yesterday you wrote" : "Last time you wrote")
                    .type(.caption, OL.sub)
                Text("“\(earlier.title)”").type(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .card(radius: 18)
            }
        } footer: {
            ButtonFooter {
                PrimaryButton("That’s my day", fill: ready ? OL.ink : OL.line,
                              color: ready ? .white : OL.muted, action: save)
                    .disabled(!ready)
                HStack(spacing: 24) {
                    Button(action: switchToMath) { Text("Switch to math").type(.caption, OL.sub) }
                        .buttonStyle(PressStyle())
                    SkipButton(skip: skip)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var earlier: Moment? {
        moments.first { $0.detail == DaySentence.momentDetail && !Calendar.current.isDateInToday($0.date) }
    }

    private func save() {
        guard !finished, DaySentence.isEnough(text) else { return }
        finished = true
        focused = false
        if !isTrial {
            context.insert(Moment(kind: .rested, title: DaySentence.cleaned(text), detail: DaySentence.momentDetail))
            try? context.save() // Autosave retries; the moment is already in the context.
        }
        done()
    }
}
