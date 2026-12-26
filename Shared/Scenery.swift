import SwiftUI
import WidgetKit

// What lies behind the digits: stars and moonlight, sunbeams, clouds, fog, lightning. Rain and snow are in Motion.swift.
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

/// A star with 4 points.
struct Sparkle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        for q in [CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.midX, y: r.minY)] {
            p.addQuadCurve(to: q, control: c)
        }
        return p
    }
}

/// Beams from one point. The angles leave out the words right below the sun.
struct Beams: Shape {
    var from: CGPoint
    /// Direction and width in degrees, clockwise from 3 o'clock.
    static let beams: [(Double, Double)] = [(116, 5), (127, 8), (141, 6), (152, 10), (166, 5), (176, 7), (189, 5)]

    func path(in r: CGRect) -> Path {
        var p = Path()
        let far = (r.width + r.height) * 1.2
        for (angle, width) in Self.beams {
            p.move(to: from)
            for a in [angle - width / 2, angle + width / 2] {
                p.addLine(to: CGPoint(x: from.x + far * cos(a * .pi / 180), y: from.y + far * sin(a * .pi / 180)))
            }
            p.closeSubpath()
        }
        return p
    }
}

/// A flash of lightning from the top to the bottom of its frame.
struct Lightning: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        p.addLines([at(0.62, 0), at(0.42, 0.24), at(0.58, 0.3), at(0.3, 0.58), at(0.47, 0.64), at(0.2, 1)])
        p.addLines([at(0.58, 0.3), at(0.8, 0.46), at(0.74, 0.54), at(0.95, 0.72)])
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

    private var even: Bool { step.isMultiple(of: 2) }
    private var side: CGFloat { even ? 1 : -1 }

    var body: some View {
        GeometryReader { g in
            let s = g.size
            ZStack {
                switch sky {
                case .clear:
                    if day { sun(s, 1) } else { night(s, 1).opacity(1 - glow) }
                case .partly:
                    if day { sun(s, 0.6) } else { night(s, 0.6).opacity(1 - glow) }
                    clouds(s, 0.07)
                case .cloud:
                    clouds(s, 0.09)
                case .fog:
                    fog(s)
                case .storm:
                    clouds(s, 0.05)
                    lightning(s)
                case .drizzle, .rain, .snow:
                    clouds(s, 0.05)
                }
                if sky.falls, sky != .snow {
                    WetGlass(step: step, light: sky == .drizzle, family: family, free: words(s))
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
            Beams(from: c)
                .fill(RadialGradient(colors: [Color.beam.opacity(0.34 * power), Color.beam.opacity(0.14 * power), Color.beam.opacity(0)], center: u, startRadius: 16, endRadius: s.width * 0.95))
                .rotationEffect(.degrees(Double(side) * 3), anchor: u)
            RadialGradient(colors: [Color.beam.opacity(0.4 * power), Color.beam.opacity(0)], center: u, startRadius: 8, endRadius: even ? 58 : 50)
        }
    }

    private func night(_ s: CGSize, _ power: Double) -> some View {
        let c = light(s), u = UnitPoint(x: c.x / max(s.width, 1), y: c.y / max(s.height, 1))
        let count = Int(Double(family == .systemLarge ? 60 : family == .systemMedium ? 34 : 14) * power)
        let free = words(s)
        // 2 lots of stars: while one grows bright the other fades
        return ZStack {
            Stars(count: count, seed: 3, free: free).stroke(.white.opacity(even ? 0.85 : 0.3), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            Stars(count: count, seed: 8, free: free).stroke(.white.opacity(even ? 0.25 : 0.7), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
            ForEach(Array(sparkles(s).enumerated()), id: \.offset) { i, p in
                let bright = even == i.isMultiple(of: 2)
                Sparkle().fill(.white.opacity(bright ? 0.95 : 0.4)).frame(width: 9, height: 9).scaleEffect(bright ? 1 : 0.6).position(p)
            }
            RadialGradient(colors: [Color.beam.opacity(0.22 * power), Color.beam.opacity(0)], center: u, startRadius: 10, endRadius: 52)
        }
    }

    /// Where small words stand: no star may look like a dot of theirs.
    private func words(_ s: CGSize) -> [CGRect] {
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

    private func clouds(_ s: CGSize, _ opacity: Double) -> some View {
        let h = min(s.height, 190)
        return ZStack {
            cloud(h * 0.8, opacity).position(x: s.width * 0.2 + side * 9, y: h * 0.72)
            cloud(h * 0.55, opacity * 0.9).position(x: s.width * 0.62 - side * 12, y: h * 0.26)
            if family == .systemLarge { cloud(h, opacity * 0.8).position(x: s.width * 0.7 + side * 10, y: s.height * 0.74) }
        }
    }

    private func cloud(_ height: CGFloat, _ opacity: Double) -> some View {
        Image(systemName: "cloud.fill").resizable().scaledToFit().frame(height: height).foregroundStyle(.white.opacity(opacity))
    }

    private func fog(_ s: CGSize) -> some View {
        let n = family == .systemLarge ? 7 : 4
        return ForEach(0..<n, id: \.self) { i in
            let to: CGFloat = i.isMultiple(of: 2) ? side : -side
            // an oval that fades to nothing on all sides: a bank of fog has no edge
            EllipticalGradient(colors: [.white.opacity(0.2), .white.opacity(0.09), .white.opacity(0)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: s.width * 1.1, height: s.height / CGFloat(n) * 1.15)
                .position(x: s.width * (i.isMultiple(of: 2) ? 0.36 : 0.64) + to * 22, y: s.height * (CGFloat(i) + 0.5) / CGFloat(n))
        }
    }

    private func lightning(_ s: CGSize) -> some View {
        let h = min(s.height, 170) * 0.86, small = family == .systemSmall
        // in the small widget the words are at the top left: the flash keeps to the right of them
        let places: [CGFloat] = small ? [0.62, 0.7] : [0.3, 0.55, 0.14, 0.42]
        return Lightning()
            .stroke(Color.sun.opacity(0.42), style: StrokeStyle(lineWidth: small ? 2 : 2.5, lineCap: .round, lineJoin: .round))
            .frame(width: h * (small ? 0.3 : 0.5), height: h)
            .position(x: s.width * places[abs(step) % places.count], y: h / 2)
            .id(step)
            .transition(.opacity)
    }
}

extension Color {
    static let beam = Color(hex: 0xFFE7A3)
}
