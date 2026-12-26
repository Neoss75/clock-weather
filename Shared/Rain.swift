import SwiftUI
import WidgetKit

/// Evenly strewn random numbers, the same for the same seed.
private struct Dice {
    var x: UInt64
    init(_ seed: Int) { x = UInt64(truncatingIfNeeded: seed &* 7919 &+ 17) }
    mutating func roll() -> CGFloat {
        x = x &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(x >> 40) / CGFloat(1 << 24)
    }
}

/// Falling drops as the eye sees them: a thin tail that swells into a round head, slightly aslant.
struct Streaks: Shape {
    var count: Int
    var seed: Int
    var length: CGFloat
    var width: CGFloat

    func path(in r: CGRect) -> Path {
        var p = Path(), dice = Dice(seed)
        guard r.width > 0, r.height > 0 else { return p }
        let cols = max(1, Int((CGFloat(count) * r.width / r.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        let w: CGFloat = r.width / CGFloat(cols), h: CGFloat = r.height / CGFloat(rows)
        // the way they fall, and the direction across it
        let dx: CGFloat = -0.17, dy: CGFloat = 0.985
        for row in 0..<rows {
            for col in 0..<cols {
                let x: CGFloat = r.minX + (CGFloat(col) + 0.05 + dice.roll() * 0.9) * w
                let y: CGFloat = r.minY + (CGFloat(row) + dice.roll() * 0.8) * h
                let size: CGFloat = 0.7 + dice.roll() * 0.6
                let l: CGFloat = length * size, q: CGFloat = width * size / 2
                let head = CGPoint(x: x + dx * l, y: y + dy * l)
                let left = CGPoint(x: head.x - dy * q, y: head.y + dx * q), right = CGPoint(x: head.x + dy * q, y: head.y - dx * q)
                p.move(to: CGPoint(x: x, y: y))
                p.addLine(to: right)
                p.addCurve(to: left, control1: CGPoint(x: right.x + dx * q * 1.4, y: right.y + dy * q * 1.4), control2: CGPoint(x: left.x + dx * q * 1.4, y: left.y + dy * q * 1.4))
                p.closeSubpath()
            }
        }
        return p
    }
}

/// One part of all the drops that sit on the glass. A drop turns the picture behind it upside down:
/// it is bright at the bottom and dark at the top, with a spark of light.
struct Beads: Shape {
    enum Part { case water, light, dark, spark }
    var part: Part
    var count: Int
    var seed: Int
    var largest: CGFloat
    /// No drops here: small words stand on it.
    var free: [CGRect]

    func path(in r: CGRect) -> Path {
        var p = Path(), dice = Dice(seed)
        guard r.width > 0, r.height > 0 else { return p }
        let cols = max(1, Int((CGFloat(count) * r.width / r.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        for row in 0..<rows {
            for col in 0..<cols {
                let x: CGFloat = r.minX + (CGFloat(col) + dice.roll()) * r.width / CGFloat(cols)
                let y: CGFloat = r.minY + (CGFloat(row) + dice.roll()) * r.height / CGFloat(rows)
                let u = dice.roll()
                // many small ones, few large ones
                let q: CGFloat = 1.1 + u * u * u * (largest - 1.1)
                if free.contains(where: { $0.insetBy(dx: -q, dy: -q).contains(CGPoint(x: x, y: y)) }) { continue }
                Self.add(part, to: &p, x, y, q)
            }
        }
        return p
    }

    static func add(_ part: Part, to p: inout Path, _ x: CGFloat, _ y: CGFloat, _ q: CGFloat) {
        func at(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: x + a * q, y: y + b * q) }
        switch part {
        case .water:
            // a little heavier at the bottom
            p.move(to: at(0, -1.05))
            p.addCurve(to: at(0, 1.15), control1: at(1.15, -1.0), control2: at(1.45, 1.15))
            p.addCurve(to: at(0, -1.05), control1: at(-1.45, 1.15), control2: at(-1.15, -1.0))
            p.closeSubpath()
        case .light, .dark:
            let s: CGFloat = part == .light ? 1 : -1
            p.move(to: at(-0.78, 0.35 * s))
            p.addQuadCurve(to: at(0.78, 0.35 * s), control: at(0, 1.7 * s))
            p.addQuadCurve(to: at(-0.78, 0.35 * s), control: at(0, 0.95 * s))
            p.closeSubpath()
        case .spark:
            let d: CGFloat = max(0.5, q * 0.2)
            p.addEllipse(in: CGRect(x: x - q * 0.35 - d, y: y - q * 0.4 - d, width: d * 2, height: d * 2))
        }
    }
}

/// One large drop.
private struct Bead: Shape {
    var part: Beads.Part
    func path(in r: CGRect) -> Path {
        var p = Path()
        Beads.add(part, to: &p, r.midX, r.midY, r.width / 2.4)
        return p
    }
}

/// Drops on the glass of the widget. Every few minutes others come; 2 run down, a bit each minute.
struct WetGlass: View {
    var step: Int
    var light: Bool
    var family: WidgetFamily
    var free: [CGRect]

    var body: some View {
        GeometryReader { g in
            let count = (family == .systemLarge ? 130 : family == .systemMedium ? 64 : 30) / (light ? 2 : 1), seed = step / 12 % 1000
            ZStack {
                ZStack {
                    beads(.water, count, seed).fill(.white.opacity(0.1))
                    beads(.dark, count, seed).fill(.black.opacity(0.16))
                    beads(.light, count, seed).fill(.white.opacity(0.34))
                    beads(.spark, count, seed).fill(.white.opacity(0.8))
                }
                .id(seed)
                .transition(.opacity)
                if !light {
                    ForEach(0..<2, id: \.self) { i in runner(i, g.size) }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .animation(.easeInOut(duration: 2), value: step)
        .clipped()
        .accessibilityHidden(true)
    }

    private func beads(_ part: Beads.Part, _ count: Int, _ seed: Int) -> Beads {
        Beads(part: part, count: count, seed: seed, largest: light ? 3 : 5.5, free: free)
    }

    private func runner(_ i: Int, _ s: CGSize) -> some View {
        // 9 minutes from the top to the bottom
        let turn = step + i * 5, at = CGFloat(turn % 9) / 8, lane = CGFloat((turn / 9 * 37 + i * 53) % 100) / 100
        let x: CGFloat = s.width * (0.05 + lane * (family == .systemSmall ? 0.9 : 0.6)), y: CGFloat = s.height * (at * 0.98 + 0.04)
        return ZStack {
            // the wet path it leaves
            Capsule().fill(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.16)], startPoint: .top, endPoint: .bottom)).frame(width: 4, height: 58).offset(y: -30)
            Bead(part: .water).fill(.white.opacity(0.16)).frame(width: 13, height: 15)
            Bead(part: .dark).fill(.black.opacity(0.18)).frame(width: 13, height: 15)
            Bead(part: .light).fill(.white.opacity(0.45)).frame(width: 13, height: 15)
            Bead(part: .spark).fill(.white.opacity(0.9)).frame(width: 13, height: 15)
        }
        .position(x: x, y: y)
        .id("\(i)-\(turn / 9)")
        .transition(.opacity)
    }
}
