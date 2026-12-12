import SwiftUI
import FormEngine

/// One place for colour, type and spacing so the app reads as one system.
enum Theme {
    static let accent = Color(red: 0.78, green: 1.0, blue: 0.24)      // electric lime
    static let background = Color.black
    static let surface = Color(white: 0.11)
    static let surfaceRaised = Color(white: 0.16)
    static let textSecondary = Color(white: 0.62)
    /// The ghost coach's figure: soft white, so the lime joints read as the thing to watch.
    static let ghost = Color(white: 0.92)
    /// Behind the ghost coach: opaque, so the figure stands alone with nothing showing through.
    static let ghostBackdrop = Color(white: 0.04)
    /// Bonus reps past the target: a reward colour that can't be mistaken for a warning.
    static let bonus = Color(red: 0.74, green: 0.62, blue: 1.0)
    /// Text and icons on top of the accent colour.
    static let onAccent = Color.black

    static func color(for severity: Severity) -> Color {
        switch severity {
        case .info: return Color(red: 0.45, green: 0.78, blue: 1.0)
        case .warning: return Color(red: 1.0, green: 0.72, blue: 0.2)
        case .critical: return Color(red: 1.0, green: 0.3, blue: 0.3)
        }
    }

    static let skeleton = Color.white.opacity(0.9)
    static let joint = accent

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static let title = Font.system(.title2, design: .rounded).weight(.semibold)
    static let body = Font.system(.body, design: .rounded)
    static let caption = Font.system(.caption, design: .rounded)
    static let mono = Font.system(.caption2, design: .monospaced)
    /// Live cues and setup lines are read from 2 m away, mid-movement: large and heavy.
    static let cue = Font.system(size: 30, weight: .bold, design: .rounded)
    static let setupLine = Font.system(size: 32, weight: .bold, design: .rounded)
    /// Solid scrim behind live text. Cheaper than a blur material over 30 fps video, and steadier to read.
    static let scrim = Color.black.opacity(0.72)

    static let corner: CGFloat = 20
    static let padding: CGFloat = 16
}
