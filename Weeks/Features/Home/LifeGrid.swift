import SwiftUI

/// The life grid: 52 columns x lifespan rows, drawn in a single Canvas
/// (4,680 cells, batched into one Path per color, so scrolling stays smooth).
///
/// - `formProgress` 0...1: how much of the grid has "formed" (cells appear in reading order).
/// - `recolorProgress` 0...1: how many of the remaining weeks have taken their
///   "how it's spent" color. 0 = all remaining weeks are amber outlines.
/// - `showsPulse`: overlay a slow amber pulse on the current week.
struct LifeGrid: View {
    let snapshot: LifeSnapshot
    var segments: [GridSegment] = []
    var formProgress: Double = 1
    var recolorProgress: Double = 0
    var showsPulse: Bool = true
    /// Week indices that get a small dot (weeks with a note).
    var marked: Set<Int> = []
    /// When set, tapping a cell reports its week index.
    var onSelectWeek: ((Int) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GridCanvas(snapshot: snapshot, segments: segments,
                   formProgress: formProgress, recolorProgress: recolorProgress, marked: marked)
            .aspectRatio(CGFloat(LifeSnapshot.columns) / CGFloat(snapshot.lifespanYears), contentMode: .fit)
            .overlay {
                if showsPulse && !reduceMotion {
                    PulseMarker(index: snapshot.currentIndex)
                        .transition(.opacity)
                }
            }
            .overlay {
                if let onSelectWeek {
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { point in
                                if let index = snapshot.index(at: point, width: geo.size.width) { onSelectWeek(index) }
                            }
                    }
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Life grid. Week \(snapshot.currentWeekNumber) of \(snapshot.totalWeeks).")
            .accessibilityAction(named: "Open this week") { onSelectWeek?(snapshot.currentIndex) }
    }
}

/// Animatable so `formProgress` / `recolorProgress` interpolate frame by frame.
private struct GridCanvas: View, Animatable {
    let snapshot: LifeSnapshot
    let segments: [GridSegment]
    var formProgress: Double
    var recolorProgress: Double
    let marked: Set<Int>

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(formProgress, recolorProgress) }
        set { formProgress = newValue.first; recolorProgress = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            let columns = LifeSnapshot.columns
            let total = snapshot.totalWeeks
            let pitch = size.width / CGFloat(columns)
            let side = pitch * 0.74
            let inset = (pitch - side) / 2
            let radius = side * 0.18

            let shown = min(total, Int((Double(total) * formProgress).rounded()))
            let current = snapshot.currentIndex
            let futureCount = max(0, total - current - 1)
            let recolored = Int((Double(futureCount) * recolorProgress).rounded())

            var lived = Path()
            var hollow = Path()
            var currentPath = Path()
            var byCategory: [LifeCategory: Path] = [:]

            // Walk the segments in step with the cell index (cells are visited in order).
            var segmentIndex = 0
            var segmentEnd = segments.first?.weeks ?? 0

            func rect(_ i: Int) -> CGRect {
                CGRect(x: CGFloat(i % columns) * pitch + inset,
                       y: CGFloat(i / columns) * pitch + inset,
                       width: side, height: side)
            }

            var i = 0
            while i < shown {
                if i < current {
                    lived.addRoundedRect(in: rect(i), cornerSize: CGSize(width: radius, height: radius))
                } else if i == current {
                    currentPath.addRoundedRect(in: rect(i), cornerSize: CGSize(width: radius, height: radius))
                } else {
                    let k = i - current - 1
                    if k < recolored, !segments.isEmpty {
                        while k >= segmentEnd, segmentIndex < segments.count - 1 {
                            segmentIndex += 1
                            segmentEnd += segments[segmentIndex].weeks
                        }
                        let category = segments[segmentIndex].category
                        byCategory[category, default: Path()]
                            .addRoundedRect(in: rect(i), cornerSize: CGSize(width: radius, height: radius))
                    } else {
                        hollow.addRoundedRect(in: rect(i).insetBy(dx: 0.3, dy: 0.3),
                                              cornerSize: CGSize(width: radius, height: radius))
                    }
                }
                i += 1
            }

            context.fill(lived, with: .color(Palette.lived))
            context.stroke(hollow, with: .color(Palette.remainingOutline), lineWidth: 0.6)
            for segment in segments {
                let category = segment.category
                if let path = byCategory[category] {
                    context.fill(path, with: .color(Palette.fill(for: category)))
                }
            }
            context.fill(currentPath, with: .color(Palette.amber))

            var dots = Path()
            for index in marked where index >= 0 && index < shown {
                dots.addEllipse(in: rect(index).insetBy(dx: side * 0.3, dy: side * 0.3))
            }
            context.fill(dots, with: .color(Palette.text))
        }
    }
}

/// A soft amber halo that breathes over the current week. Lives outside the Canvas
/// so the 4,680 cells are not redrawn every frame.
private struct PulseMarker: View {
    let index: Int
    @State private var on = false

    var body: some View {
        GeometryReader { geo in
            let pitch = geo.size.width / CGFloat(LifeSnapshot.columns)
            let col = index % LifeSnapshot.columns
            let row = index / LifeSnapshot.columns
            Circle()
                .fill(Palette.amber)
                .frame(width: pitch * 2.6, height: pitch * 2.6)
                .blur(radius: pitch * 0.6)
                .scaleEffect(on ? 1.5 : 0.7)
                .opacity(on ? 0.0 : 0.75)
                .position(x: (CGFloat(col) + 0.5) * pitch, y: (CGFloat(row) + 0.5) * pitch)
                .onAppear {
                    withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: false)) { on = true }
                }
        }
        .allowsHitTesting(false)
    }
}
