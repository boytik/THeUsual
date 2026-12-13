import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
}

enum DS {
    static let background = Color(hex: 0x0B1420)
    static let surface = Color(hex: 0x142337)
    static let raised = Color(hex: 0x1B3048)
    static let selected = Color(hex: 0x355574)
    static let border = Color(hex: 0x293D52)
    static let primarySolid = Color(hex: 0xA8CFFF)
    static let onPrimary = Color(hex: 0x102744)
    static let text = Color(hex: 0xF1F5FC)
    static let secondary = Color(hex: 0xA2B3C8)
    static let muted = Color(hex: 0x8195AE)
    static let positive = Color(hex: 0x83DCC0)
    static let negative = Color(hex: 0xF095A4)
    static let positiveSurface = Color(hex: 0x173D36)
    static let negativeSurface = Color(hex: 0x402B3A)

    static let primary = LinearGradient(colors: [Color(hex: 0xC3E0FF), Color(hex: 0x82B1F1)],
                                        startPoint: .top, endPoint: .bottom)
    static let raisedGradient = LinearGradient(colors: [Color(hex: 0x223C59), Color(hex: 0x14263B)],
                                               startPoint: .top, endPoint: .bottom)

    static let avatarPalette: [Color] = [
        Color(hex: 0xA8CFFF), Color(hex: 0x83DCC0), Color(hex: 0xF5C58A),
        Color(hex: 0xC9B6F2), Color(hex: 0xF095A4), Color(hex: 0x8FD3E8),
    ]

    static func kindColor(_ kind: PlaceKind) -> Color {
        switch kind {
        case .coffee: Color(hex: 0xF5C58A)
        case .lunch: Color(hex: 0x83DCC0)
        case .bar: Color(hex: 0xC9B6F2)
        case .other: Color(hex: 0xA8CFFF)
        }
    }

    static let radius: CGFloat = 14
    static let fieldRadius: CGFloat = 11
    static let buttonRadius: CGFloat = 13
    static let chipRadius: CGFloat = 10
    static let gutter: CGFloat = 16
    static let sectionGap: CGFloat = 20
}

extension Font {
    static let dsScreenTitle = Font.system(.largeTitle, weight: .semibold)
    static let dsHero = Font.system(size: 40, weight: .semibold).monospacedDigit()
    static let dsTitle = Font.system(.title2, weight: .semibold)
    static let dsSection = Font.system(.headline, weight: .semibold)
    static let dsBody = Font.system(.subheadline)
    static let dsButton = Font.system(.subheadline, weight: .semibold)
    static let dsCaption = Font.system(.caption)
    static let dsTicket = Font.system(.subheadline, design: .monospaced)
}
