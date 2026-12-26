import SwiftUI
import WidgetKit

/// A string of lights along the upper edge and pale snowflakes, from 25 December to 7 January.
struct Festive: View {
    var step: Int
    var family: WidgetFamily
    /// Not while it snows or rains: there is enough in the air.
    var flakes: Bool

    static func isOn(_ date: Date) -> Bool {
        let c = Calendar(identifier: .gregorian).dateComponents([.month, .day], from: date)
        return (c.month == 12 && (c.day ?? 0) >= 25) || (c.month == 1 && (c.day ?? 9) <= 7)
    }

    private static let colors: [UInt32] = [0xFF6B5E, 0xFFD15C, 0x7BE08A, 0x7CC4FF, 0xFF9EDB]
    private static let top: CGFloat = 1, sag: CGFloat = 12

    var body: some View {
        GeometryReader { g in
            let s = g.size, spans = max(2, Int((s.width / 62).rounded()))
            ZStack {
                if flakes { snowflakes(s) }
                Wire(spans: spans, top: Self.top, sag: Self.sag).stroke(.white.opacity(0.35), lineWidth: 1)
                ForEach(0..<(spans * 3), id: \.self) { i in bulb(i, at: place(i, spans, s.width)) }
            }
            .frame(width: s.width, height: s.height)
        }
        .animation(.easeInOut(duration: 1.5), value: step)
        .clipped()
        .accessibilityHidden(true)
    }

    /// 3 bulbs hang on each span.
    private func place(_ i: Int, _ spans: Int, _ width: CGFloat) -> CGPoint {
        let t: CGFloat = [0.18, 0.5, 0.82][i % 3], w: CGFloat = width / CGFloat(spans)
        return CGPoint(x: (CGFloat(i / 3) + t) * w, y: Self.top + 2 * t * (1 - t) * Self.sag)
    }

    private func bulb(_ i: Int, at p: CGPoint) -> some View {
        let c = Color(hex: Self.colors[i % Self.colors.count]), lit = (i + step).isMultiple(of: 2)
        return ZStack {
            Circle().fill(RadialGradient(colors: [c.opacity(0.6), c.opacity(0)], center: .center, startRadius: 1, endRadius: 9)).frame(width: 18, height: 18).opacity(lit ? 1 : 0.15)
            Capsule().fill(c.opacity(lit ? 1 : 0.55)).frame(width: 4.5, height: 7)
        }
        .position(x: p.x, y: p.y + 3.5)
    }

    private func snowflakes(_ s: CGSize) -> some View {
        // clear of the small words of each size
        let all: [(CGFloat, CGFloat, CGFloat)] = switch family {
        case .systemSmall: [(0.9, 0.62, 22)]
        case .systemLarge: [(0.69, 0.2, 22), (0.06, 0.12, 16), (0.45, 0.69, 24), (0.56, 0.93, 18), (0.9, 0.93, 24)]
        default: [(0.07, 0.3, 18), (0.52, 0.22, 16), (0.7, 0.62, 22), (0.22, 0.62, 14), (0.69, 0.24, 14)]
        }
        return ForEach(0..<all.count, id: \.self) { i in
            Image(systemName: "snowflake").font(.system(size: all[i].2)).foregroundStyle(.white.opacity(0.2))
                .rotationEffect(.degrees(Double((step + i) % 6000) * 30))
                .position(x: s.width * all[i].0, y: s.height * all[i].1)
        }
    }
}

private struct Wire: Shape {
    var spans: Int
    var top: CGFloat
    var sag: CGFloat

    func path(in r: CGRect) -> Path {
        var p = Path()
        let w: CGFloat = r.width / CGFloat(max(1, spans))
        p.move(to: CGPoint(x: r.minX, y: top))
        for i in 0..<spans {
            p.addQuadCurve(to: CGPoint(x: r.minX + CGFloat(i + 1) * w, y: top), control: CGPoint(x: r.minX + (CGFloat(i) + 0.5) * w, y: top + sag))
        }
        return p
    }
}
