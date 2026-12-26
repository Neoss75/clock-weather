import SwiftUI
import WidgetKit

// What lies behind the digits: stars and moonlight, sunbeams, clouds, fog. The pictures are drawn by scripts/textures.py.
// Lightning is in Storm.swift, drops on the glass and snow in Rain.swift, falling rain in Motion.swift.
// It moves once a minute, like the rest (see the top of Motion.swift). All of it is pale: the words over it must read.

/// Points strewn evenly, the same for the same seed. Drawn as lines of no length with round ends.
struct Stars: Shape {
    var count: Int
    var seed: UInt64
    /// No stars here: small words stand on it.
    var free: [CGRect]

    func path(in r: CGRect) -> Path {
        var p = Path(), x = seed &* 7919 &+ 17
        func next() -> CGFloat {
            x = x &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(x >> 40) / CGFloat(1 << 24)
        }
        guard r.width > 0, r.height > 0 else { return p }
        let cols = max(1, Int((CGFloat(count) * r.width / r.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        for row in 0..<rows {
            for col in 0..<cols {
                let a = CGPoint(x: r.minX + (CGFloat(col) + 0.05 + next() * 0.9) * r.width / CGFloat(cols),
                                y: r.minY + (CGFloat(row) + 0.05 + next() * 0.9) * r.height / CGFloat(rows))
                if free.contains(where: { $0.contains(a) }) { continue }
                p.move(to: a)
                p.addLine(to: CGPoint(x: a.x + 0.01, y: a.y))
            }
        }
        return p
    }
}

struct Scenery: View {
    var sky: Sky
    var day: Bool
    /// 0...1: dawn or dusk, which hides the stars.
    var glow: Double
    var step: Int
    var family: WidgetFamily
    var rainbow = false

    private var even: Bool { step.isMultiple(of: 2) }
    private var side: CGFloat { even ? 1 : -1 }

    var body: some View {
        GeometryReader { g in
            let s = g.size
            ZStack {
                if rainbow { Rainbow(family: family) }
                switch sky {
                case .clear:
                    if day { sun(s, 1) } else { night(s, 1).opacity(1 - glow) }
                case .partly:
                    if day { sun(s, 0.6) } else { night(s, 0.6).opacity(1 - glow) }
                    heaps(s)
                case .cloud:
                    sheet(s, day ? 0.85 : 0.5)
                case .fog:
                    fog(s)
                case .storm:
                    StormSky(step: step, family: family)
                case .drizzle, .rain, .snow:
                    sheet(s, day ? 0.75 : 0.45)
                }
                if sky.falls, sky != .snow {
                    WetGlass(step: step, light: sky == .drizzle, family: family, free: Self.words(family, s))
                }
            }
            .frame(width: s.width, height: s.height)
        }
        .animation(.easeInOut(duration: 2), value: step)
        .clipped()
        .accessibilityHidden(true)
    }

    /// The middle of the sun or the moon that ClockWidgetView draws.
    private func light(_ s: CGSize) -> CGPoint {
        family == .systemSmall ? CGPoint(x: s.width - 46, y: 36) : CGPoint(x: s.width - 55, y: 38)
    }

    private func sun(_ s: CGSize, _ power: Double) -> some View {
        let c = light(s), u = UnitPoint(x: c.x / max(s.width, 1), y: c.y / max(s.height, 1))
        return ZStack {
            Image("beams").renderingMode(.template).resizable()
                .frame(width: s.width * 2.1, height: s.width * 2.1)
                .foregroundStyle(Color.beam.opacity(0.75 * power))
                .rotationEffect(.degrees(Double(side) * 3))
                .position(c)
            RadialGradient(colors: [Color.beam.opacity(0.4 * power), Color.beam.opacity(0)], center: u, startRadius: 8, endRadius: even ? 58 : 50)
        }
    }

    private func night(_ s: CGSize, _ power: Double) -> some View {
        let c = light(s), u = UnitPoint(x: c.x / max(s.width, 1), y: c.y / max(s.height, 1))
        let count = Int(Double(family == .systemLarge ? 60 : family == .systemMedium ? 34 : 14) * power)
        let free = Self.words(family, s)
        // 2 lots of stars: while one grows bright the other fades
        return ZStack {
            Stars(count: count, seed: 3, free: free).stroke(.white.opacity(even ? 0.85 : 0.3), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            Stars(count: count, seed: 8, free: free).stroke(.white.opacity(even ? 0.25 : 0.7), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
            ForEach(Array(sparkles(s).enumerated()), id: \.offset) { i, p in
                let bright = even == i.isMultiple(of: 2)
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0.3), .white.opacity(0)], center: .center, startRadius: 0.6, endRadius: 4.5)).frame(width: 9, height: 9).opacity(bright ? 1 : 0.5).scaleEffect(bright ? 1 : 0.6).position(p)
            }
            if power == 1, Meteor.falls(step) { Meteor(step: step, family: family).id(step).transition(.opacity) }
            RadialGradient(colors: [Color.beam.opacity(0.22 * power), Color.beam.opacity(0)], center: u, startRadius: 10, endRadius: 52)
        }
    }

    /// Where small words stand: no star may look like a dot of theirs.
    static func words(_ family: WidgetFamily, _ s: CGSize) -> [CGRect] {
        switch family {
        case .systemSmall:
            [CGRect(x: 0, y: 0, width: s.width - 78, height: 58), CGRect(x: 0, y: s.height - 38, width: s.width, height: 38)]
        case .systemLarge:
            [CGRect(x: s.width - 100, y: 62, width: 100, height: 90), CGRect(x: 0, y: 122, width: s.width, height: 118), CGRect(x: 0, y: 244, width: s.width * 0.45, height: s.height),
             CGRect(x: s.width * 0.58, y: 244, width: s.width, height: s.height)]
        default:
            [CGRect(x: s.width - 100, y: 62, width: 100, height: s.height), CGRect(x: 0, y: s.height - 38, width: s.width, height: 38)]
        }
    }

    private func sparkles(_ s: CGSize) -> [CGPoint] {
        family == .systemSmall
            ? [CGPoint(x: s.width - 84, y: 17), CGPoint(x: s.width - 13, y: 66)]
            : [CGPoint(x: 26, y: 17), CGPoint(x: s.width * 0.4, y: 13), CGPoint(x: s.width - 104, y: 24), CGPoint(x: s.width - 17, y: 60)]
    }

    /// Separate clouds, clear of the small words.
    private func heaps(_ s: CGSize) -> some View {
        let h: CGFloat = min(s.height, 176), small = family == .systemSmall, power = day ? 1.0 : 0.55
        return ZStack {
            heap("cumulus2", h * (small ? 1.0 : 1.2)).opacity(0.38 * power).position(x: s.width * (small ? 0.45 : 0.27) + side * 7, y: h * (small ? 0.56 : 0.5))
            if !small { heap("cumulus", h * 0.85).opacity(0.3 * power).position(x: s.width * 0.67 - side * 9, y: h * 0.24) }
            if family == .systemLarge { heap("cumulus2", h * 1.3).opacity(0.17 * power).position(x: s.width * 0.6 + side * 9, y: s.height * 0.76) }
        }
    }

    private func heap(_ name: String, _ width: CGFloat) -> some View {
        Image(name).resizable().scaledToFit().frame(width: width).colorMultiply(day ? .white : Color(hex: 0x9FB0DC))
    }

    /// A closed sheet of clouds, thicker at the top.
    private func sheet(_ s: CGSize, _ power: Double) -> some View {
        CloudSheet(size: s, shift: side * 8)
            .opacity(power)
            .mask(LinearGradient(colors: [.black, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom))
    }

    /// 2 banks of fog that pass each other.
    private func fog(_ s: CGSize) -> some View {
        ZStack {
            Image("fog").resizable().frame(width: s.width * 1.35, height: s.height * 1.1).opacity(day ? 0.42 : 0.26).position(x: s.width / 2 + side * 24, y: s.height / 2)
            Image("fog").resizable().frame(width: s.width * 1.5, height: s.height * 1.2).scaleEffect(x: -1, y: -1).opacity(day ? 0.28 : 0.18).position(x: s.width / 2 - side * 30, y: s.height / 2)
        }
    }
}

struct CloudSheet: View {
    var size: CGSize
    var shift: CGFloat

    var body: some View {
        Image("overcast").resizable().scaledToFill()
            .frame(width: size.width + 24, height: size.height)
            .clipped()
            .position(x: size.width / 2 + shift, y: size.height / 2)
    }
}

extension Color {
    static let beam = Color(hex: 0xFFE7A3)
}
