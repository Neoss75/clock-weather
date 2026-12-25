import SwiftUI

/// The typefaces of the clock. `ratio`: about how many font sizes wide "00:00" is, to fill the room.
enum Face: String, CaseIterable {
    case thin, bold, narrow, regular, rounded, serif, mono

    var ratio: CGFloat {
        switch self {
        case .thin: 2.2
        case .bold: 2.45
        case .narrow: 1.75
        case .regular: 2.75
        case .rounded: 2.85
        case .serif: 2.75
        case .mono: 3.1
        }
    }

    func font(_ size: CGFloat) -> Font {
        switch self {
        case .thin: .system(size: size, weight: .light).width(.condensed)
        case .bold: .system(size: size, weight: .bold).width(.condensed)
        case .narrow: .system(size: size, weight: .regular).width(.compressed)
        case .regular: .system(size: size, weight: .regular)
        case .rounded: .system(size: size, weight: .semibold, design: .rounded)
        case .serif: .system(size: size, weight: .regular, design: .serif)
        case .mono: .system(size: size, weight: .regular, design: .monospaced)
        }
    }
}

/// The colours of the digits. All are light: every ground of the widget is of a middle or dark tone.
enum Ink: String, CaseIterable {
    case white, yellow, orange, coral, pink, lilac, sky, mint

    var color: Color {
        switch self {
        case .white: .white
        case .yellow: Color(hex: 0xFFE27A)
        case .orange: Color(hex: 0xFFC08A)
        case .coral: Color(hex: 0xFFB3A6)
        case .pink: Color(hex: 0xFFB8DC)
        case .lilac: Color(hex: 0xD9C6FF)
        case .sky: Color(hex: 0xA8E1FF)
        case .mint: Color(hex: 0xA6F5CF)
        }
    }
}

/// The line around the digits.
enum Edge: String { case none, dark, light, same }

/// The shadow of the digits.
enum Shade: String { case none, soft, strong }

/// All that one picture of the widget needs.
struct ClockModel {
    var date: Date
    var weather: Weather?
    var battery: Battery?
    var alarm: Date?
    var hasPlace: Bool
    var face: Face = .thin
    var ink: Ink = .white
    /// 0...1: how solid the digits are.
    var solid: Double = 1
    var edge: Edge = .none
    var shade: Shade = .none
    var showsBattery = true
    var showsAlarm = true

    var hour: Weather.Hour? { weather?.hour(at: date) }
    var sky: Sky { hour?.sky ?? .cloud }
    var isDay: Bool { hour?.day ?? (7..<20).contains(Calendar.current.component(.hour, from: date)) }
    /// Grows by one each minute: this is what the weather moves by.
    var step: Int { Int(date.timeIntervalSinceReferenceDate / 60) }

    /// Hours and minutes in the 12 or 24 hours of the iPhone, without AM and PM.
    var time: String { Self.clock(date) }

    static func clock(_ date: Date, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = .autoupdatingCurrent
        f.timeZone = zone
        let is12 = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)?.contains("a") ?? false
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = is12 ? "h:mm" : "HH:mm"
        return f.string(from: date)
    }

    static func say(_ date: Date, _ template: String, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.timeZone = zone
        f.dateFormat = template
        return f.string(from: date)
    }
}

extension Sky {
    /// The ground of the widget: top and bottom.
    func ground(day: Bool) -> [Color] {
        let c: (UInt32, UInt32) = switch (self, day) {
        case (.clear, true): (0x1259B0, 0x2272C4)
        case (.clear, false): (0x0B1238, 0x232B6B)
        case (.partly, true): (0x1F5C9E, 0x3A74AE)
        case (.partly, false): (0x111A3C, 0x2B3867)
        case (.cloud, true): (0x315F86, 0x477397)
        case (.cloud, false): (0x17233A, 0x2C3E5C)
        case (.fog, true): (0x3D6A78, 0x4B7683)
        case (.fog, false): (0x1B2E36, 0x33505B)
        case (.drizzle, true): (0x1D5672, 0x2F7090)
        case (.drizzle, false): (0x0F2433, 0x1E4056)
        case (.rain, true): (0x164763, 0x256485)
        case (.rain, false): (0x0A1D2B, 0x163A50)
        case (.snow, true): (0x3C5FA3, 0x4E74B8)
        case (.snow, false): (0x19264F, 0x344A84)
        case (.storm, true): (0x2B2A5E, 0x474A8C)
        case (.storm, false): (0x141331, 0x2D2D5E)
        }
        return [Color(hex: c.0), Color(hex: c.1)]
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    static let sun = Color(hex: 0xFFD15C)
    static let water = Color(hex: 0xA5DEFF)
}
