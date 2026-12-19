import SteadyCore
import SwiftUI

/// Steady's colour tokens for SwiftUI. Each one resolves from `Palette` in Core (where the
/// contrast rules are tested) for the view's colour scheme and contrast, so light, dark and
/// Increase Contrast each get their own values (D-40, D-41).
enum SteadyColor {
    static let canvas = PaletteColor { $0.canvas }
    static let surface = PaletteColor { $0.surface }
    static let raised = PaletteColor { $0.raised }
    static let separator = PaletteColor { $0.separator }

    static let textPrimary = PaletteColor { $0.textPrimary }
    static let textSecondary = PaletteColor { $0.textSecondary }
    static let textTertiary = PaletteColor { $0.textTertiary }

    /// Fill or stroke only, never text (D-41).
    static let accent = PaletteColor { $0.accent }
    /// Text and symbols on an accent fill.
    static let onAccent = PaletteColor { $0.onAccent }
}

/// A palette token as a `ShapeStyle`: usable wherever SwiftUI takes a colour or style
/// (`foregroundStyle`, `background`, `fill`).
struct PaletteColor: ShapeStyle {
    let pick: @Sendable (Palette) -> SRGBColor

    init(_ pick: @escaping @Sendable (Palette) -> SRGBColor) {
        self.pick = pick
    }

    func resolve(in environment: EnvironmentValues) -> Color {
        let appearance = Appearance(
            colorScheme: environment.colorScheme, contrast: environment.colorSchemeContrast)
        return Color(pick(Palette.forAppearance(appearance)))
    }
}

extension Appearance {
    /// The Steady appearance for SwiftUI's colour scheme and contrast (Increase Contrast
    /// shows up as `.increased`).
    init(colorScheme: ColorScheme, contrast: ColorSchemeContrast) {
        let increased = contrast == .increased
        self = switch colorScheme {
        case .dark: increased ? .darkIncreasedContrast : .dark
        default: increased ? .lightIncreasedContrast : .light
        }
    }
}

extension Color {
    init(_ color: SRGBColor) {
        let c = color.unitComponents
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue)
    }
}
