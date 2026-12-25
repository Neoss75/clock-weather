import SwiftUI

/// Where the sun is on its way: night, dawn, day or dusk.
struct Sun {
    var day: Bool
    /// 0 = night, 1 = day, between them around sunrise and sunset.
    var light: Double
    /// 0...1: the red of dawn or dusk, strongest at the very sunrise or sunset.
    var glow: Double
    var rising: Bool
    /// Dawn and dusk colour the sky from this long before to this long after.
    static let half: TimeInterval = 45 * 60
}

extension Weather {
    /// nil when the forecast has no sunrise for the day: an old file, a polar day or night.
    func sun(at date: Date) -> Sun? {
        guard hour(at: date) != nil, let today = days.last(where: { $0.date <= date }), today.sunrise != nil else { return nil }
        // a sunset may fall after midnight, so the days beside this one count too
        let events = days.flatMap { d in [d.sunrise.map { (date: $0, rising: true) }, d.sunset.map { (date: $0, rising: false) }].compactMap { $0 } }.sorted { $0.date < $1.date }
        guard let near = events.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }) else { return nil }
        let day = events.last { $0.date <= date }?.rising ?? false
        let x = date.timeIntervalSince(near.date) / Sun.half
        guard abs(x) < 1 else { return Sun(day: day, light: day ? 1 : 0, glow: 0, rising: near.rising) }
        let g = 1 - abs(x)
        return Sun(day: day, light: near.rising ? (x + 1) / 2 : (1 - x) / 2, glow: g * g * (3 - 2 * g), rising: near.rising)
    }

    /// The first rain, snow or storm within 12 hours, when it is dry now.
    func coming(at date: Date) -> Hour? {
        guard let now = hour(at: date), !now.sky.falls else { return nil }
        return hours.first { $0.date > date && $0.date <= date.addingTimeInterval(12 * 3600) && $0.sky.falls }
    }
}

enum Moon {
    /// How far the moon is ahead of the sun, in degrees: 0 new, 90 first quarter, 180 full, 270 last quarter.
    /// The main terms from J. Meeus, "Astronomical Algorithms", chapter 48; good to about a degree.
    static func angle(at date: Date) -> Double {
        let t = (date.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545) / 36525
        let d = 297.8501921 + 445267.1114034 * t, sun = 357.5291092 + 35999.0502909 * t, moon = 134.9633964 + 477198.8675055 * t
        func s(_ x: Double) -> Double { sin(x * .pi / 180) }
        let e = d + 6.289 * s(moon) - 2.1 * s(sun) + 1.274 * s(2 * d - moon) + 0.658 * s(2 * d) + 0.214 * s(2 * moon) + 0.11 * s(d)
        let r = e.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }
}

/// The lit part of the moon: half of its edge and the oval line between light and shadow.
struct MoonLight: Shape {
    var angle: Double

    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), radius = min(r.width, r.height) / 2
        let grows = angle < 180, a: CGFloat = (grows ? angle : 360 - angle) * .pi / 180
        // a growing moon is lit on the right
        let side: CGFloat = grows ? 1 : -1, bend: CGFloat = cos(a) * radius
        var p = Path()
        let n = 48
        for i in 0...n {
            let v: CGFloat = CGFloat(i) / CGFloat(n) * .pi
            let q = CGPoint(x: c.x + side * radius * sin(v), y: c.y - radius * cos(v))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        for i in 0...n {
            let v: CGFloat = CGFloat(n - i) / CGFloat(n) * .pi
            p.addLine(to: CGPoint(x: c.x + side * bend * sin(v), y: c.y - radius * cos(v)))
        }
        p.closeSubpath()
        return p
    }
}

struct MoonDisc: View {
    var angle: Double
    /// South of the equator the moon is seen upside down.
    var south: Bool
    var size: CGFloat

    /// The dark seas: x, y and size, in parts of the disc.
    private static let seas: [(CGFloat, CGFloat, CGFloat)] = [(0.36, 0.32, 0.26), (0.62, 0.36, 0.18), (0.3, 0.6, 0.2), (0.66, 0.66, 0.13), (0.52, 0.8, 0.09)]

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(0.13))
            // so that a new moon is not a hole in the sky
            Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.8)
            ZStack {
                Color.moon
                ForEach(0..<Self.seas.count, id: \.self) { i in
                    let s = Self.seas[i]
                    Circle().fill(Color(hex: 0xB98F45).opacity(0.42)).frame(width: size * s.2, height: size * s.2).position(x: size * s.0, y: size * s.1)
                }
            }
            .clipShape(MoonLight(angle: angle))
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(south ? 180 : 0))
    }
}

extension Color {
    static let moon = Color(hex: 0xFFE3A0)
}
