import Foundation

/// The four appearances Steady draws in: the system's light/dark setting, each with and
/// without Increase Contrast (D-40: dark-first, follows the system).
public enum Appearance: String, Sendable, CaseIterable {
    case dark
    case light
    case darkIncreasedContrast
    case lightIncreasedContrast

    public var isDark: Bool { self == .dark || self == .darkIncreasedContrast }
    public var isIncreasedContrast: Bool { self == .darkIncreasedContrast || self == .lightIncreasedContrast }
}

/// Steady's colour tokens for one appearance (D-40, D-41). "Quiet notebook calm": warm
/// neutral surfaces in three steps, three text roles, hairline separators, and one accent.
///
/// Rules the tests enforce (`PaletteTests`):
/// - every text role reaches `ContrastMinimum.text` (4.5:1) on every surface;
/// - the label on an accent fill reaches 4.5:1 on the accent;
/// - the accent reaches `ContrastMinimum.nonText` (3:1) on every surface, except in `.light`
///   (see `accentBelowNonTextMinimum`);
/// - with Increase Contrast, separators reach 3:1 too.
public struct Palette: Sendable, Hashable {
    /// The window background behind content.
    public let canvas: SRGBColor
    /// Grouped content on the canvas (cards, sections).
    public let surface: SRGBColor
    /// Content above a surface (popovers, hovered or selected rows).
    public let raised: SRGBColor
    /// Hairlines between rows and sections.
    public let separator: SRGBColor

    /// Titles, values, body text.
    public let textPrimary: SRGBColor
    /// Labels, captions, the "≈" estimate state (D-43).
    public let textSecondary: SRGBColor
    /// Least important text that must still be read (hints, footnotes).
    public let textTertiary: SRGBColor

    /// The orange accent (D-41). A fill or a stroke (timer dot, counted-course marker,
    /// primary button), **never text**.
    public let accent: SRGBColor
    /// Text and symbols drawn on an accent fill (e.g. the primary button's label).
    public let onAccent: SRGBColor

    /// The surfaces text may sit on.
    public var surfaces: [SRGBColor] { [canvas, surface, raised] }
    /// The text roles.
    public var textRoles: [SRGBColor] { [textPrimary, textSecondary, textTertiary] }

    public static func forAppearance(_ appearance: Appearance) -> Palette {
        switch appearance {
        case .dark: dark
        case .light: light
        case .darkIncreasedContrast: darkIncreasedContrast
        case .lightIncreasedContrast: lightIncreasedContrast
        }
    }

    // MARK: Accent (D-41, final values decided in M5)

    /// The owner's preferred orange; on dark surfaces 7.0–8.6:1.
    public static let accentDark = SRGBColor(hex: 0xFF9A2D)
    /// The deeper orange for light surfaces. Only 2.3–2.6:1 there (below 3:1); accepted by the
    /// owner on 2026-12-16 because the accent is never the only cue (D-43 marks states by
    /// shape and typography) and Increase Contrast switches to `accentLightIncreasedContrast`.
    public static let accentLight = SRGBColor(hex: 0xF58209)
    /// Light with Increase Contrast: ≥ 4.6:1 on its surfaces, takes a white label.
    public static let accentLightIncreasedContrast = SRGBColor(hex: 0xB34D00)

    /// The appearances whose accent is allowed below `ContrastMinimum.nonText` on their
    /// surfaces (owner decision, D-41).
    public static let accentBelowNonTextMinimum: Set<Appearance> = [.light]

    // MARK: Palettes

    private static let ink = SRGBColor(hex: 0x1F1C19)

    public static let dark = Palette(
        canvas: SRGBColor(hex: 0x161513),
        surface: SRGBColor(hex: 0x1E1C1A),
        raised: SRGBColor(hex: 0x292724),
        separator: SRGBColor(hex: 0x3A3733),
        textPrimary: SRGBColor(hex: 0xEDE9E3),
        textSecondary: SRGBColor(hex: 0xABA49B),
        textTertiary: SRGBColor(hex: 0x9A938A),
        accent: accentDark,
        onAccent: ink)

    public static let light = Palette(
        canvas: SRGBColor(hex: 0xFAF8F5),
        surface: SRGBColor(hex: 0xF2EFEA),
        raised: SRGBColor(hex: 0xFFFFFF),
        separator: SRGBColor(hex: 0xDDD8D0),
        textPrimary: ink,
        textSecondary: SRGBColor(hex: 0x5C564E),
        textTertiary: SRGBColor(hex: 0x6B645B),
        accent: accentLight,
        onAccent: ink)

    public static let darkIncreasedContrast = Palette(
        canvas: SRGBColor(hex: 0x0D0C0B),
        surface: SRGBColor(hex: 0x1A1917),
        raised: SRGBColor(hex: 0x262421),
        separator: SRGBColor(hex: 0x77716A),
        textPrimary: SRGBColor(hex: 0xFFFFFF),
        textSecondary: SRGBColor(hex: 0xD2CCC4),
        textTertiary: SRGBColor(hex: 0xBAB3AA),
        accent: accentDark,
        onAccent: SRGBColor(hex: 0x000000))

    public static let lightIncreasedContrast = Palette(
        canvas: SRGBColor(hex: 0xFFFFFF),
        surface: SRGBColor(hex: 0xF3F1ED),
        raised: SRGBColor(hex: 0xFFFFFF),
        separator: SRGBColor(hex: 0x8A847C),
        textPrimary: SRGBColor(hex: 0x000000),
        textSecondary: SRGBColor(hex: 0x3D3832),
        textTertiary: SRGBColor(hex: 0x4E4841),
        accent: accentLightIncreasedContrast,
        onAccent: SRGBColor(hex: 0xFFFFFF))
}
