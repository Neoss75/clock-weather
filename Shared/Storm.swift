import SwiftUI
import WidgetKit

/// The way of a flash of lightning: each piece is broken in the middle, again and again, and arms leave it on the way down.
private struct Bolt {
    var main: [CGPoint]
    var arms: [[CGPoint]] = []

    /// From the top edge at `x`, `height` down.
    init(x: CGFloat, height: CGFloat, seed: Int) {
        var dice = Dice(seed)
        main = Self.jagged(CGPoint(x: x, y: -4), CGPoint(x: x + (dice.roll() - 0.5) * height * 0.45, y: height), 5, &dice)
        for (i, at) in [7, 12, 17, 22].enumerated() {
            let a = main[at]
            // the arms leave to both sides in turn, and get shorter
            let side: CGFloat = i.isMultiple(of: 2) == (dice.roll() < 0.5) ? 1 : -1
            let l: CGFloat = height * (0.2 + dice.roll() * 0.2) * (1 - CGFloat(i) * 0.12)
            let turn: CGFloat = 0.5 + dice.roll() * 0.5
            let arm = Self.jagged(a, CGPoint(x: a.x + side * l * sin(turn), y: a.y + l * cos(turn)), 3, &dice)
            arms.append(arm)
            if i < 2 {
                let b = arm[4], m: CGFloat = l * 0.45
                arms.append(Self.jagged(b, CGPoint(x: b.x + side * m * 0.25, y: b.y + m), 2, &dice))
            }
        }
    }

    private static func jagged(_ a: CGPoint, _ b: CGPoint, _ depth: Int, _ dice: inout Dice) -> [CGPoint] {
        var all = [a, b]
        for _ in 0..<depth {
            var next: [CGPoint] = [all[0]]
            for i in 1..<all.count {
                let p = all[i - 1], q = all[i], dx: CGFloat = q.x - p.x, dy: CGFloat = q.y - p.y
                let off: CGFloat = (dice.roll() - 0.5) * 0.42
                next.append(CGPoint(x: (p.x + q.x) / 2 - dy * off, y: (p.y + q.y) / 2 + dx * off))
                next.append(q)
            }
            all = next
        }
        return all
    }
}

/// The light around the flash: its lines, to be stroked.
private struct BoltLines: Shape {
    var bolt: Bolt
    var arms: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        if arms { for a in bolt.arms { p.addLines(a) } } else { p.addLines(bolt.main) }
        return p
    }
}

/// The flash itself: thick at the top and sharp at the end.
private struct BoltCore: Shape {
    var bolt: Bolt
    var width: CGFloat

    func path(in r: CGRect) -> Path {
        var p = Path()
        Self.add(bolt.main, from: width, to: width * 0.3, &p)
        for a in bolt.arms { Self.add(a, from: width * 0.5, to: 0.2, &p) }
        return p
    }

    /// One outline: down the left side and up the right one. Few points, for the widget keeps 90 pictures in little memory.
    private static func add(_ all: [CGPoint], from: CGFloat, to: CGFloat, _ p: inout Path) {
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0..<all.count {
            let a = all[max(0, i - 1)], b = all[min(all.count - 1, i + 1)]
            let dx: CGFloat = b.x - a.x, dy: CGFloat = b.y - a.y, l: CGFloat = max(0.01, (dx * dx + dy * dy).squareRoot())
            let half: CGFloat = (from + (to - from) * CGFloat(i) / CGFloat(all.count - 1)) / 2
            left.append(CGPoint(x: all[i].x - dy / l * half, y: all[i].y + dx / l * half))
            right.append(CGPoint(x: all[i].x + dy / l * half, y: all[i].y - dx / l * half))
        }
        p.addLines(left + right.reversed())
        p.closeSubpath()
    }
}

struct StormSky: View {
    var step: Int
    var family: WidgetFamily

    private static let glow = Color(hex: 0x9DA8FF), core = Color(hex: 0xF3F4FF)

    var body: some View {
        GeometryReader { g in
            let s = g.size, h: CGFloat = min(s.height, 176), small = family == .systemSmall
            // in the small widget the words are at the top left: the flash keeps to the right of them
            let places: [CGFloat] = small ? [0.6, 0.66, 0.57] : [0.32, 0.58, 0.16, 0.45, 0.64]
            let k = abs(step), x: CGFloat = s.width * places[k % places.count]
            ZStack {
                clouds(s, h)
                ZStack {
                    // the cloud lit from within
                    EllipticalGradient(colors: [Self.glow.opacity(0.5), Self.glow.opacity(0.16), Self.glow.opacity(0)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                        .frame(width: h * 1.5, height: h * 0.9).position(x: x, y: h * 0.06)
                    if !small { flash(Bolt(x: s.width * places[(k + 2) % places.count], height: h * 0.42, seed: k % 1000 + 500), width: 0.9).opacity(0.4) }
                    flash(Bolt(x: x, height: h * 0.82, seed: k % 1000), width: small ? 2 : 2.4)
                }
                .id(step)
                .transition(.opacity)
                // the whole sky is bright for a moment when the minute changes
                Color(hex: 0xDDE2FF)
                    .opacity(0)
                    .id("sky \(step)")
                    .transition(.asymmetric(insertion: .modifier(active: Glare(on: true), identity: Glare(on: false)), removal: .identity))
            }
            .frame(width: s.width, height: s.height)
        }
        .animation(.easeOut(duration: 1.2), value: step)
        .clipped()
        .accessibilityHidden(true)
    }

    private func flash(_ b: Bolt, width: CGFloat) -> some View {
        ZStack {
            // wide pale lines over each other make the glow
            line(b, false, width * 7, 0.07)
            line(b, false, width * 4.2, 0.11)
            line(b, false, width * 2.4, 0.2)
            line(b, true, width * 2.6, 0.08)
            line(b, true, width * 1.4, 0.14)
            BoltCore(bolt: b, width: width).fill(Self.core.opacity(0.88))
        }
        // it fades towards the ground
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.5), .init(color: .black.opacity(0.35), location: 1)], startPoint: .top, endPoint: .bottom))
    }

    private func line(_ b: Bolt, _ arms: Bool, _ width: CGFloat, _ opacity: Double) -> some View {
        BoltLines(bolt: b, arms: arms).stroke(Self.glow.opacity(opacity), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// Heavy dark clouds along the upper edge, over each other.
    private func clouds(_ s: CGSize, _ h: CGFloat) -> some View {
        let side: CGFloat = step.isMultiple(of: 2) ? 1 : -1
        let all: [(CGFloat, CGFloat, CGFloat)] = [(0.02, 0.02, 0.62), (0.3, -0.06, 0.7), (0.62, 0.0, 0.66), (0.95, -0.02, 0.72), (0.46, 0.08, 0.46), (0.8, 0.1, 0.42)]
        return ForEach(0..<all.count, id: \.self) { i in
            Image(systemName: "cloud.fill").resizable().scaledToFit().frame(height: h * all[i].2)
                .foregroundStyle(LinearGradient(colors: [.black.opacity(0.3), .black.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                .position(x: s.width * all[i].0 + (i.isMultiple(of: 2) ? side : -side) * 6, y: h * all[i].1)
        }
    }
}

private struct Glare: ViewModifier {
    var on: Bool
    func body(content: Content) -> some View { content.overlay(Color(hex: 0xDDE2FF).opacity(on ? 0.5 : 0)) }
}
