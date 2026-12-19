import Foundation
import Testing
@testable import SteadyCore

@Suite("Design palette")
struct PaletteTests {
    @Test(arguments: Appearance.allCases)
    func everyTextRoleReadsOnEverySurface(_ appearance: Appearance) {
        let palette = Palette.forAppearance(appearance)
        for text in palette.textRoles {
            for surface in palette.surfaces {
                let ratio = contrastRatio(text, surface)
                #expect(ratio >= ContrastMinimum.text, "\(appearance): \(text) on \(surface) = \(ratio)")
            }
        }
    }

    @Test(arguments: Appearance.allCases)
    func labelOnAccentReads(_ appearance: Appearance) {
        let palette = Palette.forAppearance(appearance)
        let ratio = contrastRatio(palette.onAccent, palette.accent)
        #expect(ratio >= ContrastMinimum.text, "\(appearance): \(ratio)")
    }

    @Test(arguments: Appearance.allCases)
    func accentStandsOutFromSurfaces(_ appearance: Appearance) {
        let palette = Palette.forAppearance(appearance)
        let lowest = palette.surfaces.map { contrastRatio(palette.accent, $0) }.min()!
        if Palette.accentBelowNonTextMinimum.contains(appearance) {
            // The recorded exception (D-41): still clearly visible, just below 3:1.
            #expect(lowest >= 2.2, "\(appearance): \(lowest)")
        } else {
            #expect(lowest >= ContrastMinimum.nonText, "\(appearance): \(lowest)")
        }
    }

    /// Increase Contrast must actually raise the accent and the separators to 3:1.
    @Test func increaseContrastNeedsNoException() {
        for appearance in Appearance.allCases where appearance.isIncreasedContrast {
            #expect(!Palette.accentBelowNonTextMinimum.contains(appearance))
            let palette = Palette.forAppearance(appearance)
            for surface in palette.surfaces {
                #expect(contrastRatio(palette.separator, surface) >= ContrastMinimum.nonText, "\(appearance)")
            }
        }
    }

    @Test func darkFirstSurfacesGetLighterWhenRaised() {
        for appearance in Appearance.allCases where appearance.isDark {
            let p = Palette.forAppearance(appearance)
            #expect(p.canvas.relativeLuminance < p.surface.relativeLuminance)
            #expect(p.surface.relativeLuminance < p.raised.relativeLuminance)
        }
    }

    /// D-41's final values.
    @Test func accentValues() {
        #expect(Palette.dark.accent.description == "#FF9A2D")
        #expect(Palette.darkIncreasedContrast.accent.description == "#FF9A2D")
        #expect(Palette.light.accent.description == "#F58209")
        #expect(Palette.lightIncreasedContrast.accent.description == "#B34D00")
    }

    /// The app's `AccentColor` asset (system controls) must match the palette's accent in all
    /// four appearances.
    @Test func accentAssetMatchesPalette() throws {
        let root = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appending(path: "Steady/Resources/Assets.xcassets/AccentColor.colorset/Contents.json")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let entries = json["colors"] as! [[String: Any]]

        var found: [Appearance: SRGBColor] = [:]
        for entry in entries {
            let traits = (entry["appearances"] as? [[String: String]]) ?? []
            let isDark = traits.contains { $0["appearance"] == "luminosity" && $0["value"] == "dark" }
            let isHigh = traits.contains { $0["appearance"] == "contrast" && $0["value"] == "high" }
            let appearance: Appearance = switch (isDark, isHigh) {
            case (false, false): .light
            case (true, false): .dark
            case (false, true): .lightIncreasedContrast
            case (true, true): .darkIncreasedContrast
            }
            let color = (entry["color"] as! [String: Any])
            #expect(color["color-space"] as? String == "srgb")
            let components = color["components"] as! [String: String]
            func byte(_ key: String) -> UInt8 { UInt8(components[key]!.dropFirst(2), radix: 16)! }
            found[appearance] = SRGBColor(red: byte("red"), green: byte("green"), blue: byte("blue"))
        }
        for appearance in Appearance.allCases {
            #expect(found[appearance] == Palette.forAppearance(appearance).accent, "\(appearance)")
        }
    }
}
