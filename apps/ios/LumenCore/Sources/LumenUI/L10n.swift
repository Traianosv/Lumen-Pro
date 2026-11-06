// Localised UI strings (PRD 5.7: all UI strings externalised).
// Source of truth: Resources/Localizable.xcstrings (String Catalog).
// https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog
// Every lookup also carries its English text as the default value, because
// SwiftPM only compiles String Catalogs when full Xcode is installed (ADR-010):
// Xcode builds use the catalog (with translations), Command Line Tools builds
// show English instead of raw keys.
import Foundation

enum L10n {
    static func string(_ key: String, _ english: String) -> String {
        String(localized: String.LocalizationValue(key), table: nil, bundle: .module,
               comment: nil).nonKey(key) ?? english
    }
}

extension String {
    /// nil when the lookup fell back to the key itself (catalog not compiled).
    fileprivate func nonKey(_ key: String) -> String? { self == key ? nil : self }
}
