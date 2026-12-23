import SwiftUI

/// A line icon exported from Figma.
struct Icon: View {
    let name: String
    let size: CGFloat
    var color: Color = OL.ink

    init(_ name: String, _ size: CGFloat, _ color: Color = OL.ink) {
        self.name = name
        self.size = size
        self.color = color
    }

    var body: some View {
        Image("Icons/\(name)")
            .resizable()
            .frame(width: size, height: size)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

/// An icon centered in a filled circle.
struct IconCircle: View {
    let icon: String
    var diameter: CGFloat = 40
    var iconSize: CGFloat = 20
    var fill: Color = .white
    var color: Color = OL.ink

    var body: some View {
        Icon(icon, iconSize, color)
            .frame(width: diameter, height: diameter)
            .background(fill, in: Circle())
    }
}

extension View {
    /// White card with a soft shadow.
    func card(radius: CGFloat = 22, border: Bool = false, shadow: Double = 0.06) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius)
                .fill(.white)
                .shadow(color: .black.opacity(shadow), radius: 10, y: 6)
        }
        .overlay {
            if border { RoundedRectangle(cornerRadius: radius).strokeBorder(OL.line, lineWidth: 1) }
        }
    }

    /// Flat grey card.
    func softCard(radius: CGFloat = 18, fill: Color = OL.card) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
    }
}

/// Dims while pressed and changes nothing else, so buttons look as drawn.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct PrimaryButton: View {
    let title: String
    var fill: Color = OL.ink
    var color: Color = .white
    var action: () -> Void = {}

    init(_ title: String, fill: Color = OL.ink, color: Color = .white, action: @escaping () -> Void = {}) {
        self.title = title
        self.fill = fill
        self.color = color
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .type(.option, color)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(fill, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// Progress ring. The band is 9% of the diameter, as in Figma.
struct Ring<Center: View>: View {
    let progress: Double
    var color: Color = OL.green
    var track: Color = OL.line
    var diameter: CGFloat
    @ViewBuilder var center: Center

    var body: some View {
        let width = diameter * 0.09
        ZStack {
            Circle().strokeBorder(track, lineWidth: width)
            Circle()
                .inset(by: width / 2)
                .trim(from: 0, to: progress)
                .stroke(color, lineWidth: width)
                .rotationEffect(.degrees(-90))
            center
        }
        .frame(width: diameter, height: diameter)
    }
}

/// A photo at 30% over white, behind every app screen.
struct PhotoBackground: View {
    let name: String?
    var opacity: Double = 0.3

    var body: some View {
        Color.white
            .overlay {
                if let name {
                    Image("Photos/\(name)").resizable().scaledToFill().opacity(opacity)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// The frame every screen shares: background, scrolling body with 24pt margins, fixed footer.
struct Screen<Content: View, Footer: View>: View {
    var photo: String?
    var spacing: CGFloat = 14
    var alignment: HorizontalAlignment = .leading
    var scrolls = true
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            if scrolls {
                ScrollView {
                    column
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                // Keeps scrolled content out from under the status bar.
                .clipped()
            } else {
                column.frame(maxHeight: .infinity, alignment: .top)
            }
            footer
        }
        .background { PhotoBackground(name: photo) }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var column: some View {
        VStack(alignment: alignment, spacing: spacing) { content }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }
}

/// Footer holding one or two full-width buttons.
struct ButtonFooter<Buttons: View>: View {
    @ViewBuilder var buttons: Buttons

    var body: some View {
        VStack(spacing: 12) { buttons }
            .padding(.horizontal, 24)
            // Figma draws the home indicator, so the gap below the button is 25pt.
            .padding(.bottom, 4)
    }
}
