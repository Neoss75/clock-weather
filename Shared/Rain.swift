import SwiftUI
import WidgetKit

/// Evenly strewn random numbers, the same for the same seed.
struct Dice {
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
    /// Keeps every drop whole inside the frame.
    var whole = false

    func path(in all: CGRect) -> Path {
        var r = all
        if whole { r.size.height = max(1, r.height - length * 1.3 - width) }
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

/// The outline of a drop on glass, a little heavier at the bottom.
private struct Bead: Shape {
    static func add(to p: inout Path, _ x: CGFloat, _ y: CGFloat, _ q: CGFloat) {
        func at(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: x + a * q, y: y + b * q) }
        p.move(to: at(0, -1.05))
        p.addCurve(to: at(0, 1.15), control1: at(1.15, -1.0), control2: at(1.45, 1.15))
        p.addCurve(to: at(0, -1.05), control1: at(-1.45, 1.15), control2: at(-1.15, -1.0))
        p.closeSubpath()
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        Self.add(to: &p, r.midX, r.midY, r.width / 2.4)
        return p
    }
}

/// A drop large enough to see into. It turns the picture behind it upside down: dark at the top, bright at the bottom,
/// with a spark of light.
private struct Drop: View {
    var q: CGFloat
    var body: some View {
        ZStack {
            Bead().fill(LinearGradient(stops: [.init(color: .black.opacity(0.2), location: 0), .init(color: .white.opacity(0.06), location: 0.4), .init(color: .white.opacity(0.42), location: 1)],
                                       startPoint: .top, endPoint: .bottom))
            Bead().stroke(.white.opacity(0.16), lineWidth: 0.5)
            Ellipse().fill(.white.opacity(0.85)).frame(width: q * 0.5, height: q * 0.34).rotationEffect(.degrees(-35)).offset(x: -q * 0.36, y: -q * 0.48)
        }
        .frame(width: q * 2.4, height: q * 2.4)
    }
}

/// The small drops, all in one shape: the water or the sparks.
private struct Mist: Shape {
    var spots: [Spot]
    var sparks: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        for s in spots {
            if sparks {
                let d: CGFloat = max(0.4, s.q * 0.22)
                p.addEllipse(in: CGRect(x: s.x - s.q * 0.35 - d, y: s.y - s.q * 0.4 - d, width: d * 2, height: d * 2))
            } else {
                Bead.add(to: &p, s.x, s.y, s.q)
            }
        }
        return p
    }
}

/// A place for a drop, and half its width.
private struct Spot {
    var x, y, q: CGFloat

    static func strewn(_ count: Int, _ seed: Int, _ largest: CGFloat, _ size: CGSize, free: [CGRect]) -> [Spot] {
        var all: [Spot] = [], dice = Dice(seed)
        guard size.width > 0, size.height > 0 else { return all }
        let cols = max(1, Int((CGFloat(count) * size.width / size.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        for row in 0..<rows {
            for col in 0..<cols {
                let x: CGFloat = (CGFloat(col) + dice.roll()) * size.width / CGFloat(cols)
                let y: CGFloat = (CGFloat(row) + dice.roll()) * size.height / CGFloat(rows)
                let u = dice.roll()
                // many small ones, few large ones
                let q: CGFloat = 1.1 + u * u * u * (largest - 1.1)
                // none where small words stand
                if free.contains(where: { $0.insetBy(dx: -q, dy: -q).contains(CGPoint(x: x, y: y)) }) { continue }
                all.append(Spot(x: x, y: y, q: q))
            }
        }
        return all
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
            let all = Spot.strewn(count, seed, light ? 3 : 5.5, g.size, free: free)
            let small = all.filter { $0.q < 2.6 }, big = all.filter { $0.q >= 2.6 }
            ZStack {
                ZStack {
                    Mist(spots: small, sparks: false).fill(.white.opacity(0.2))
                    Mist(spots: small, sparks: true).fill(.white.opacity(0.7))
                    ForEach(0..<big.count, id: \.self) { i in Drop(q: big[i].q).position(x: big[i].x, y: big[i].y) }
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

    private func runner(_ i: Int, _ s: CGSize) -> some View {
        // 9 minutes from the top to the bottom
        let turn = step + i * 5, at = CGFloat(turn % 9) / 8, lane = CGFloat((turn / 9 * 37 + i * 53) % 100) / 100
        let x: CGFloat = s.width * (0.05 + lane * (family == .systemSmall ? 0.9 : 0.6)), y: CGFloat = s.height * (at * 0.98 + 0.04)
        // unseen while it passes small words
        let hidden = free.contains { $0.insetBy(dx: -8, dy: -8).contains(CGPoint(x: x, y: y)) }
        return ZStack {
            // the wet path it leaves
            Capsule().fill(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom)).frame(width: 3.5, height: 50).offset(y: -28)
            Drop(q: 5.5)
        }
        .opacity(hidden ? 0 : 1)
        .position(x: x, y: y)
        .id("\(i)-\(turn / 9)")
        .transition(.opacity)
    }
}

private struct Flakes: Shape {
    var spots: [Spot]
    func path(in r: CGRect) -> Path {
        var p = Path()
        for s in spots { p.addEllipse(in: CGRect(x: s.x - s.q, y: s.y - s.q, width: s.q * 2, height: s.q * 2)) }
        return p
    }
}

/// Snow in depth: far flakes are dust, near ones large and out of focus. Each minute new ones come down, the near ones faster.
struct Snowfall: View {
    var step: Int
    var family: WidgetFamily

    var body: some View {
        GeometryReader { g in
            let s = g.size, count = family == .systemLarge ? 60 : family == .systemMedium ? 30 : 16, seed = step % 1000 * 3
            // nothing bright comes to rest among small words, where it would look like a dot of theirs
            let free = Scenery.words(family, s)
            let far = Spot.strewn(count * 3, seed, 1.1, s, free: []).map { Spot(x: $0.x, y: $0.y, q: 0.7) }
            let middle = Spot.strewn(count * 2, seed + 1, 2.1, s, free: free)
            let near = Spot.strewn(max(4, count / 4), seed + 2, 1.2, s, free: free)
            ZStack {
                sheet(2) { Flakes(spots: far).fill(.white.opacity(0.3)) }
                sheet(1.7) { Flakes(spots: middle).fill(.white.opacity(0.5)) }
                sheet(1.3) {
                    ForEach(0..<near.count, id: \.self) { i in
                        let d: CGFloat = 9 + CGFloat(i % 4) * 2.5
                        Circle().fill(RadialGradient(colors: [.white.opacity(0.5), .white.opacity(0.32), .white.opacity(0)], center: .center, startRadius: 0, endRadius: d / 2))
                            .frame(width: d, height: d).position(x: near[i].x, y: near[i].y)
                    }
                }
            }
            .frame(width: s.width, height: s.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func sheet<V: View>(_ seconds: Double, @ViewBuilder _ flakes: () -> V) -> some View {
        ZStack {
            ZStack { flakes() }.id(step).transition(.push(from: .top))
        }
        .animation(.linear(duration: seconds), value: step)
    }
}
