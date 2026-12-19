import Foundation
import Testing
@testable import SteadyCore

@Suite("WCAG contrast")
struct ContrastTests {
    private let white = SRGBColor(hex: 0xFFFFFF)
    private let black = SRGBColor(hex: 0x000000)

    @Test func luminanceEndpoints() {
        #expect(white.relativeLuminance == 1)
        #expect(black.relativeLuminance == 0)
    }

    /// Reference values from the WCAG definition and widely published checker results.
    @Test(arguments: [
        (0x000000, 0xFFFFFF, 21.0),
        (0xFFFFFF, 0xFFFFFF, 1.0),
        (0x767676, 0xFFFFFF, 4.54),   // the classic lightest grey that passes AA on white
        (0x777777, 0xFFFFFF, 4.48),   // …and the one that fails
        (0xFF0000, 0xFFFFFF, 4.00),
        (0x0000FF, 0xFFFFFF, 8.59),
        (0x00FF00, 0x000000, 15.30),
        (0x808080, 0x000000, 5.32),
    ])
    func knownPairs(foreground: UInt32, background: UInt32, expected: Double) {
        let ratio = contrastRatio(SRGBColor(hex: foreground), SRGBColor(hex: background))
        #expect(abs(ratio - expected) < 0.01, "\(SRGBColor(hex: foreground)) on \(SRGBColor(hex: background)): \(ratio)")
    }

    @Test func symmetric() {
        let a = SRGBColor(hex: 0xFF9A2D)
        let b = SRGBColor(hex: 0x1E1C1A)
        #expect(contrastRatio(a, b) == contrastRatio(b, a))
    }

    @Test func lowChannelsUseTheLinearSegment() {
        // 10/255 ≈ 0.0392 is below the 0.04045 threshold: linear part, value / 12.92.
        let dim = SRGBColor(red: 10, green: 10, blue: 10)
        #expect(abs(dim.relativeLuminance - (10.0 / 255) / 12.92) < 1e-12)
    }

    @Test func hexParsing() {
        #expect(SRGBColor(hexString: "#FF9A2D") == SRGBColor(red: 0xFF, green: 0x9A, blue: 0x2D))
        #expect(SRGBColor(hexString: "f58209") == SRGBColor(hex: 0xF58209))
        #expect(SRGBColor(hexString: "#FFF") == nil)
        #expect(SRGBColor(hexString: "#GG0000") == nil)
        #expect(SRGBColor(hexString: "#FF9A2D00") == nil)
        #expect(SRGBColor(hex: 0xB34D00).description == "#B34D00")
    }
}
