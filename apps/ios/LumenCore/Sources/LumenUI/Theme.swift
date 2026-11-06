// Neutral interface tones (PRD 7.1 "Neutral colours": mid-grey UI with an 18%
// grey option, so the interface does not bias colour judgement). Every tone
// is achromatic; the only colour in the UI comes from the photo and the
// colour-label chips.
import SwiftUI

public enum InterfaceTone: String, CaseIterable, Codable, Sendable {
    /// Dark neutral grey, the default.
    case dark
    /// 18% reflectance grey (L* 50 ≈ sRGB 0.466), the photographers' reference grey.
    case midGrey18

    public var titleKey: (key: String, english: String) {
        switch self {
        case .dark: ("tone.dark", "Dark grey")
        case .midGrey18: ("tone.midgrey", "18% grey")
        }
    }
}

/// Grey levels (sRGB-encoded 0..1) for one tone. Kept as numbers so contrast
/// can be tested (PRD 5.6 accessibility).
public struct Palette: Equatable, Sendable {
    public let background: Double
    public let panel: Double
    public let control: Double
    public let text: Double
    public let secondaryText: Double
    public let separator: Double

    public static func `for`(_ tone: InterfaceTone) -> Palette {
        switch tone {
        case .dark:
            Palette(background: 0.11, panel: 0.15, control: 0.22, text: 0.93,
                    secondaryText: 0.68, separator: 0.26)
        case .midGrey18:
            // 18% grey surround around the image. Panels sit a little lighter
            // so black text keeps WCAG contrast; the surround is what matters
            // for colour judgement.
            Palette(background: 0.466, panel: 0.53, control: 0.60, text: 0.0,
                    secondaryText: 0.10, separator: 0.40)
        }
    }

    /// WCAG 2 relative luminance of an sRGB grey.
    /// https://www.w3.org/TR/WCAG21/#dfn-relative-luminance
    public static func luminance(_ v: Double) -> Double {
        v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    /// WCAG 2 contrast ratio between two sRGB greys.
    /// https://www.w3.org/TR/WCAG21/#dfn-contrast-ratio
    public static func contrast(_ a: Double, _ b: Double) -> Double {
        let (l1, l2) = (luminance(a), luminance(b))
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    func color(_ v: Double) -> Color { Color(.sRGB, white: v, opacity: 1) }
    var backgroundColor: Color { color(background) }
    var panelColor: Color { color(panel) }
    var controlColor: Color { color(control) }
    var textColor: Color { color(text) }
    var secondaryTextColor: Color { color(secondaryText) }
    var separatorColor: Color { color(separator) }
}
