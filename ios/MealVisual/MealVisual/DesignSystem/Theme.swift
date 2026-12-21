import SwiftUI

/// Midnight Kitchen color tokens from `docs/client-architecture.md`.
enum Theme {
    static let canvas = Color(hex: 0x00132C)
    static let cardSurface = Color(hex: 0x001C3B)
    static let surfaceContainerHigh = Color(hex: 0x0A2A4F)

    static let primaryAccent = Color(hex: 0xAAFFD8)
    static let errorContainer = Color(hex: 0x930013)
    static let onErrorContainer = Color(hex: 0xFFDAD7)

    static let tertiaryContainer = Color(hex: 0xFFC2C7)
    static let onTertiaryContainer = Color(hex: 0xA22E44)

    static let neutralInfoText = Color(hex: 0xBCCAC1)
    static let neutralInfoBorder = Color(hex: 0x3D4A43)
    static let nonProfilePossibleText = Color(hex: 0xD5E3FF)
    static let nonProfilePossibleBorder = Color(hex: 0x86948C)
}

private extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
