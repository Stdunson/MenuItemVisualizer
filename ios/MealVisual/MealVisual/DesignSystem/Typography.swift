import SwiftUI

/// Typography tokens using Alatsi, Instrument Sans, and Source Code Pro.
/// Every style uses `Font.custom(_:size:relativeTo:)` to scale with Dynamic Type up to AX5.
enum Typography {
    // MARK: - Display & Headings (Alatsi)
    static let display = Font.custom("Alatsi-Regular", size: 32, relativeTo: .largeTitle)
    static let title = Font.custom("Alatsi-Regular", size: 24, relativeTo: .title2)
    static let titleSmall = Font.custom("Alatsi-Regular", size: 20, relativeTo: .title3)

    // MARK: - Body & UI (Instrument Sans)
    static let headline = Font.custom("InstrumentSans-SemiBold", size: 17, relativeTo: .headline)
    static let body = Font.custom("InstrumentSans-Regular", size: 17, relativeTo: .body)
    static let bodyMedium = Font.custom("InstrumentSans-Medium", size: 17, relativeTo: .body)
    static let callout = Font.custom("InstrumentSans-Regular", size: 16, relativeTo: .callout)
    static let subheadline = Font.custom("InstrumentSans-Regular", size: 15, relativeTo: .subheadline)
    static let footnote = Font.custom("InstrumentSans-Regular", size: 13, relativeTo: .footnote)
    static let caption = Font.custom("InstrumentSans-Medium", size: 12, relativeTo: .caption)

    // MARK: - Monospace (Source Code Pro)
    static let monoPrice = Font.custom("SourceCodePro-Medium", size: 15, relativeTo: .subheadline)
    static let monoCode = Font.custom("SourceCodePro-Regular", size: 13, relativeTo: .footnote)
    static let monoBadge = Font.custom("SourceCodePro-SemiBold", size: 12, relativeTo: .caption)
}
