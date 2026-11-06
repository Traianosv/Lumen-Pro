// Behaviour of the precision slider (PRD 7.1 "Precise input": every slider
// accepts a typed value, a two-finger fine drag at 10x precision and keyboard
// arrows; double-tap resets). Pure value type, unit-tested.
import Foundation

public struct SliderSpec: Equatable, Sendable {
    public let range: ClosedRange<Double>
    public let defaultValue: Double
    /// Arrow-key step; Shift+arrow moves 10 steps.
    public let step: Double
    public let decimals: Int
    /// Unit suffix, e.g. " EV", " K".
    public let unit: String

    public init(range: ClosedRange<Double>, defaultValue: Double, step: Double, decimals: Int,
                unit: String = "")
    {
        self.range = range
        self.defaultValue = defaultValue
        self.step = step
        self.decimals = decimals
        self.unit = unit
    }

    /// Exposure in stops (OEF tone.exposure_ev, -10..10; slider shows ±5).
    public static let exposure = SliderSpec(range: -5...5, defaultValue: 0, step: 0.01, decimals: 2, unit: " EV")
    /// Unitless -100..100 slider (OEF slider100).
    public static let slider100 = SliderSpec(range: -100...100, defaultValue: 0, step: 1, decimals: 0)
    /// White balance temperature in kelvin (OEF wb.temp_k, 2000..50000).
    public static let temperature = SliderSpec(range: 2000...50000, defaultValue: 5500, step: 50, decimals: 0, unit: " K")
}

public struct PrecisionSliderModel: Equatable, Sendable {
    public let spec: SliderSpec
    public private(set) var value: Double

    /// Fine drag divides movement by this factor (PRD 7.1: 10x precision).
    public static let fineFactor = 10.0

    public init(spec: SliderSpec, value: Double? = nil) {
        self.spec = spec
        self.value = Self.clamp(value ?? spec.defaultValue, spec.range)
    }

    static func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double {
        v.isFinite ? min(max(v, r.lowerBound), r.upperBound) : r.lowerBound
    }

    var span: Double { spec.range.upperBound - spec.range.lowerBound }

    /// Position 0..1 of the value on the track.
    public var fraction: Double { (value - spec.range.lowerBound) / span }

    public mutating func set(_ v: Double) { value = Self.clamp(rounded(v), spec.range) }

    /// Rounds to the slider's displayed precision, so the typed and shown values agree.
    func rounded(_ v: Double) -> Double {
        let p = pow(10, Double(spec.decimals))
        return (v * p).rounded() / p
    }

    /// Drag along a track `trackWidth` points wide: the full width covers the
    /// whole range, a fine drag covers a tenth of it.
    public mutating func drag(by points: Double, trackWidth: Double, fine: Bool) {
        guard trackWidth > 0 else { return }
        let delta = points / trackWidth * span / (fine ? Self.fineFactor : 1)
        // Unrounded inside a gesture would drift; round to the next finer decimal.
        let p = pow(10, Double(spec.decimals + (fine ? 1 : 0)))
        value = Self.clamp(((value + delta) * p).rounded() / p, spec.range)
    }

    /// Arrow keys: one step, or ten with Shift.
    public mutating func nudge(up: Bool, large: Bool) {
        set(value + (up ? 1 : -1) * spec.step * (large ? 10 : 1))
    }

    /// Double-tap / ⌥⌫.
    public mutating func reset() { value = spec.defaultValue }

    /// Typed entry. Accepts the user's locale ("0,35" in Greek or German) and a
    /// trailing unit; returns false and leaves the value unchanged if unreadable.
    @discardableResult
    public mutating func setTyped(_ text: String, locale: Locale = .current) -> Bool {
        var cleaned = text.trimmingCharacters(in: .whitespaces)
        let unit = spec.unit.trimmingCharacters(in: .whitespaces)
        if !unit.isEmpty, cleaned.lowercased().hasSuffix(unit.lowercased()) {
            cleaned = String(cleaned.dropLast(unit.count)).trimmingCharacters(in: .whitespaces)
        }
        cleaned = cleaned.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "−", with: "-")
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        if let n = formatter.number(from: cleaned)?.doubleValue ?? Double(cleaned) {
            set(n)
            return true
        }
        return false
    }

    /// Displayed value with sign, decimals and unit, e.g. "+0.35 EV", "-12".
    public func text(locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = spec.decimals
        formatter.maximumFractionDigits = spec.decimals
        formatter.usesGroupingSeparator = spec.range.upperBound >= 10_000
        let body = formatter.string(from: NSNumber(value: abs(value))) ?? "\(abs(value))"
        let signed = spec.range.lowerBound < 0
        let sign = !signed || value == 0 ? "" : (value > 0 ? "+" : "−")
        return sign + body + spec.unit
    }
}
