import SteadyCore
import SwiftUI

/// Whether a value counts toward a profile's result (D-43, §7.3).
enum CountingMark: Sendable, Hashable {
    /// Nothing to say (most places outside the report).
    case none
    /// Counted: a small accent dot.
    case counted
    /// Counted twice: the dot and "×2".
    case countedTwice
    /// Not counted: in parentheses, like "(07)" on the official Zeugnis.
    case notCounted
}

/// A value shown with its state (D-43). States use shape and typography, never extra hues:
/// - official: regular;
/// - estimate: "≈" and the secondary text colour;
/// - projected: italic with a dotted underline;
/// - not counted: in parentheses; counted: an accent dot; counted twice: the dot and "×2".
///
/// `text` is already formatted (a formatter, never string concatenation, so German shows
/// "9,4"). VoiceOver reads the value and its state as one element.
struct MarkedValue: View {
    let text: String
    var state: ValueState = .official
    var counting: CountingMark = .none
    var font: Font = SteadyFont.value

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            valueText
            switch counting {
            case .counted:
                CountedDot()
            case .countedTwice:
                CountedDot()
                Text("×2")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            case .none, .notCounted:
                EmptyView()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private var valueText: Text {
        var shown = text
        if state == .estimate { shown = String(localized: "≈ \(shown)") }
        if counting == .notCounted { shown = String(localized: "(\(shown))") }
        let base = Text(verbatim: shown).font(font)
        switch state {
        case .official:
            return base.foregroundStyle(SteadyColor.textPrimary)
        case .estimate:
            return base.foregroundStyle(SteadyColor.textSecondary)
        case .projected:
            return base.italic().underline(pattern: .dot).foregroundStyle(SteadyColor.textPrimary)
        }
    }

    private var accessibilityText: String {
        Self.spokenText(text, state: state, counting: counting)
    }

    /// The value and its state as VoiceOver reads it, e.g. "11, counted twice".
    static func spokenText(_ text: String, state: ValueState, counting: CountingMark) -> String {
        var parts = text
        switch state {
        case .official: break
        case .estimate: parts = String(localized: "\(parts), estimate")
        case .projected: parts = String(localized: "\(parts), projected")
        }
        switch counting {
        case .none: break
        case .counted: parts = String(localized: "\(parts), counted")
        case .countedTwice: parts = String(localized: "\(parts), counted twice")
        case .notCounted: parts = String(localized: "\(parts), not counted")
        }
        return parts
    }
}

/// The accent dot marking a counted value. A fill, never text (D-41).
struct CountedDot: View {
    var body: some View {
        Circle()
            .fill(SteadyColor.accent)
            .frame(width: 6, height: 6)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
            .accessibilityHidden(true)
    }
}

#Preview("States") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        MarkedValue(text: "11")
        MarkedValue(text: "9,4", state: .estimate)
        MarkedValue(text: "9", state: .projected)
        MarkedValue(text: "12", counting: .counted)
        MarkedValue(text: "13", counting: .countedTwice)
        MarkedValue(text: "07", counting: .notCounted)
        MarkedValue(text: "8", state: .projected, counting: .notCounted)
    }
    .padding(Spacing.xl)
    .background(SteadyColor.canvas)
}
