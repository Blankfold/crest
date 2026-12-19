import SwiftUI

/// Text styles (D-40). Built on the system text styles so they follow the platform's sizes;
/// every style that can show a number uses tabular (monospaced-digit) numerals, so columns
/// of grades and durations line up.
enum SteadyFont {
    /// The title of a main-window page.
    static let pageTitle = Font.title2.weight(.semibold)
    /// A group heading inside a page.
    static let sectionTitle = Font.headline
    /// Running text and row titles.
    static let body = Font.body.monospacedDigit()
    /// Labels and secondary row text.
    static let label = Font.callout.monospacedDigit()
    /// Captions, footnotes, small markers ("×2").
    static let caption = Font.caption.monospacedDigit()
    /// A number that is the point of the row (a grade, a duration).
    static let value = Font.body.weight(.medium).monospacedDigit()
    /// A large figure (a countdown, a total).
    static let figure = Font.system(.title, design: .default).weight(.medium).monospacedDigit()
}

/// The spacing scale: multiples of 4 points.
enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// Corner radii.
enum Radius {
    static let control: CGFloat = 6
    static let card: CGFloat = 10
}

/// A one-pixel separator line (D-40: hairline separators).
struct Hairline: View {
    enum Axis { case horizontal, vertical }

    var axis: Axis = .horizontal
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let thickness = 1 / max(displayScale, 1)
        Rectangle()
            .fill(SteadyColor.separator)
            .frame(
                width: axis == .vertical ? thickness : nil,
                height: axis == .horizontal ? thickness : nil)
            .accessibilityHidden(true)
    }
}
