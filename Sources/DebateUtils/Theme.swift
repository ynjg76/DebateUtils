import AppKit
import DebateFormats
import SwiftUI

/// Debaters flow in two pens, one for each team. The app does the same.
enum Theme {
    private static let firstInk = dynamic(light: (0.09, 0.27, 0.62), dark: (0.55, 0.72, 1.0))
    private static let secondInk = dynamic(light: (0.70, 0.13, 0.16), dark: (1.0, 0.56, 0.53))
    static let alertColor = dynamic(light: (0.62, 0.33, 0.0), dark: (1.0, 0.72, 0.30))
    static let alert = Color(nsColor: alertColor)

    static func ink(_ team: Team) -> NSColor { team == .first ? firstInk : secondInk }

    private typealias Parts = (red: CGFloat, green: CGFloat, blue: CGFloat)

    private static func dynamic(light: Parts, dark: Parts) -> NSColor {
        NSColor(name: nil) { appearance in
            let parts = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
        }
    }
}
