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
    case white, yellow, orange, coral, pink, lilac, sky, mint, gold, ice, sunset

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
        case .gold: Color(hex: 0xFFD978)
        case .ice: Color(hex: 0xC4E8FF)
        case .sunset: Color(hex: 0xFFB39A)
        }
    }

    /// From the top of the digits to the bottom.
    var shades: [Color] {
        switch self {
        case .gold: [Color(hex: 0xFFF6CF), Color(hex: 0xFFD978), Color(hex: 0xF0AE3C)]
        case .ice: [.white, Color(hex: 0xC4E8FF), Color(hex: 0x7CC9FF)]
        case .sunset: [Color(hex: 0xFFE59A), Color(hex: 0xFFB08C), Color(hex: 0xFF9CC4)]
        default: [color, color]
        }
    }
}

/// The line around the digits.
enum Edge: String { case none, dark, light, same }

/// The shadow of the digits.
enum Shade: String { case none, soft, strong }

/// What the weather leaves on the digits. `auto`: what the weather of the moment would.
enum Coat: String { case auto, none, frost, ice, wet, snow }

/// What stands below the digits beside the alarm.
enum Line: String { case none, feels, hours, sun, air }

/// All that one picture of the widget needs.
struct ClockModel {
    var date: Date
    var weather: Weather?
    /// The next ring; nil when the alarm is off.
    var alarm: Date?
    var alarmDays = ""
    var hasPlace: Bool
    var face: Face = .thin
    var ink: Ink = .white
    /// 0...1: how solid the digits are.
    var solid: Double = 1
    var edge: Edge = .none
    var shade: Shade = .none
    var coat: Coat = .auto
    var showsAlarm = true
    var showsRange = false
    var line: Line = .none
    var festive = true
    /// Shown when the widget has a city of its own.
    var city: String?
    /// Only for the screenshots: a phase other than today's.
    var moonAngle: Double?

    var hour: Weather.Hour? { weather?.hour(at: date) }
    var today: Weather.Day? { hour == nil ? nil : weather?.days.last { $0.date <= date } }
    var sky: Sky { hour?.sky ?? .cloud }
    var sun: Sun? { weather?.sun(at: date) }
    var isDay: Bool { sun?.day ?? hour?.day ?? (7..<20).contains(Calendar.current.component(.hour, from: date)) }
    /// The sun is out and it rained within the last 2 hours.
    var rainbow: Bool {
        guard isDay, sky == .clear || sky == .partly, let w = weather else { return false }
        return w.hours.contains { $0.date < date && $0.date > date.addingTimeInterval(-3 * 3600) && [.rain, .drizzle, .storm].contains($0.sky) }
    }

    /// What lies on the digits now, never `auto`.
    var cover: Coat {
        guard coat == .auto else { return coat }
        guard let h = hour else { return .none }
        switch h.sky {
        case .rain, .drizzle, .storm: return .wet
        case .snow: return .snow
        default:
            let c = (Weather.imperial ? (h.temp - 32) * 5 / 9 : h.temp).rounded()
            return c <= -10 ? .ice : c < 0 ? .frost : .none
        }
    }

    var moon: Double { moonAngle ?? Moon.angle(at: date) }
    var south: Bool { (weather?.place.latitude ?? 0) < 0 }

    /// The weather in a word, or what is about to fall: "Снег с 18:00".
    func words(zone: TimeZone = .current) -> String {
        weather?.coming(at: date).map { $0.sky.word + " с " + Self.clock($0.date, zone: zone) } ?? sky.word
    }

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
    /// The ground of the widget: top, middle and bottom. Around sunrise and sunset it goes from the night to the day
    /// and takes on the red of the sky, the less of it the thicker the clouds.
    func ground(day: Bool, sun: Sun?) -> [Color] {
        let light = sun?.light ?? (day ? 1 : 0), n = shades(day: false), d = shades(day: true)
        let top = Tone(n.0).mixed(with: Tone(d.0), light), bottom = Tone(n.1).mixed(with: Tone(d.1), light)
        let base = [top, top.mixed(with: bottom, 0.5), bottom]
        guard let sun, sun.glow > 0 else { return base.map(\.color) }
        // pink in the morning, orange in the evening; dark enough for white words
        let red: [UInt32] = sun.rising ? [0x34508C, 0x71528A, 0xA85574] : [0x2C2F6B, 0x743F6C, 0xA84E38]
        let strength: Double = switch self {
        case .clear: 1
        case .partly: 0.9
        case .cloud: 0.5
        case .fog, .drizzle, .snow: 0.4
        case .rain, .storm: 0.25
        }
        return zip(base, red).map { $0.mixed(with: Tone($1), strength * sun.glow).color }
    }

    private func shades(day: Bool) -> (UInt32, UInt32) {
        switch (self, day) {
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
        case (.storm, true): (0x2C3550, 0x4C5A7C)
        case (.storm, false): (0x10131F, 0x2B3350)
        }
    }
}

/// A colour that can be mixed.
private struct Tone {
    var r, g, b: Double

    init(r: Double, g: Double, b: Double) { (self.r, self.g, self.b) = (r, g, b) }
    init(_ hex: UInt32) { self.init(r: Double(hex >> 16 & 255) / 255, g: Double(hex >> 8 & 255) / 255, b: Double(hex & 255) / 255) }

    func mixed(with o: Tone, _ part: Double) -> Tone {
        Tone(r: r + (o.r - r) * part, g: g + (o.g - g) * part, b: b + (o.b - b) * part)
    }

    var color: Color { Color(red: r, green: g, blue: b) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    static let sun = Color(hex: 0xFFD15C)
    static let water = Color(hex: 0xA5DEFF)
}
