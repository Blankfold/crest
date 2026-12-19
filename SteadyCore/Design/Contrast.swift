import Foundation

/// An opaque 8-bit sRGB colour, as design tokens are written (`#FF9A2D`). Pure data, so the
/// palette and its contrast checks live in Core and are tested without a UI (PLAN M5).
public struct SRGBColor: Sendable, Hashable, CustomStringConvertible {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// `0xFF9A2D` → red FF, green 9A, blue 2D.
    public init(hex: UInt32) {
        precondition(hex <= 0xFF_FFFF, "SRGBColor(hex:) takes 0xRRGGBB")
        self.init(
            red: UInt8((hex >> 16) & 0xFF),
            green: UInt8((hex >> 8) & 0xFF),
            blue: UInt8(hex & 0xFF))
    }

    /// `"#FF9A2D"` or `"FF9A2D"`; `nil` for anything else.
    public init?(hexString: String) {
        let digits = hexString.hasPrefix("#") ? hexString.dropFirst() : Substring(hexString)
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else {
            return nil
        }
        self.init(hex: value)
    }

    /// `#RRGGBB`, upper case.
    public var description: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    /// The components as 0…1 values (gamma-encoded sRGB), for building platform colours.
    public var unitComponents: (red: Double, green: Double, blue: Double) {
        (Double(red) / 255, Double(green) / 255, Double(blue) / 255)
    }

    /// WCAG 2.x relative luminance, 0 (black) … 1 (white).
    public var relativeLuminance: Double {
        let (r, g, b) = unitComponents
        return 0.2126 * Self.linearized(r) + 0.7152 * Self.linearized(g) + 0.0722 * Self.linearized(b)
    }

    /// The sRGB transfer function inverted, with WCAG's threshold 0.04045.
    private static func linearized(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}

/// WCAG 2.x contrast ratio between two opaque colours: 1 (same) … 21 (black on white).
/// Symmetric. Display and design checks only (D-22 allows `Double` here).
public func contrastRatio(_ a: SRGBColor, _ b: SRGBColor) -> Double {
    let la = a.relativeLuminance
    let lb = b.relativeLuminance
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

/// WCAG 2.x minimum contrast ratios.
public enum ContrastMinimum {
    /// Body text, SC 1.4.3 (AA).
    public static let text = 4.5
    /// Graphics and control boundaries needed to understand the UI, SC 1.4.11.
    public static let nonText = 3.0
}
