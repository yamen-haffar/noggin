// Shared colours and small helpers.
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Palette {
    static let ink = Color(hex: 0x3B2230)
    static let pink = Color(hex: 0xF6A9C1)
    static let paleFill = Color(hex: 0xF3C4D2)
    static let pinkLine = Color(hex: 0xC4577D)
    static let tiredFill = Color(hex: 0xDDBACB)
    static let tiredLine = Color(hex: 0x9A6F86)
    static let sickFill = Color(hex: 0xC8DBA4)
    static let sickLine = Color(hex: 0x6F8B55)
    static let blush = Color(hex: 0xE8608A, opacity: 0.45)
    static let band = Color(hex: 0xE24A4A)
    static let health = Color(hex: 0xE8749A)
    static let energy = Color(hex: 0xE9A93B)
    static let work = Color(hex: 0x3F8F6A)
    static let waste = Color(hex: 0xD9534F)
}

/// 4980 seconds -> "1h 23m"
func formatDuration(_ seconds: Double) -> String {
    let minutes = Int(seconds / 60)
    if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
    return "\(minutes)m"
}
