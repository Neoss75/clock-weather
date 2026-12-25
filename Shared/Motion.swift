import SwiftUI

// WidgetKit plays no endless animation. It animates the way from one entry to the next, for 2 seconds at most.
// The entries are a minute apart, so the weather moves once a minute, together with the clock.

/// A sheet of drops or flakes, the same for the same seed.
struct Drops: Shape {
    var snow: Bool
    var count: Int
    var seed: Int

    func path(in r: CGRect) -> Path {
        var p = Path(), x = UInt64(truncatingIfNeeded: seed &* 7919 &+ 17)
        func next() -> CGFloat {
            x = x &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(x >> 40) / CGFloat(1 << 24)
        }
        guard r.width > 0, r.height > 0 else { return p }
        let cols = max(2, Int((CGFloat(count) * r.width / r.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        let w = r.width / CGFloat(cols), h = r.height / CGFloat(rows), length = min(h * 0.5, 12)
        for row in 0..<rows {
            for col in 0..<cols {
                let a = CGPoint(x: r.minX + (CGFloat(col) + 0.3 + next() * 0.4) * w, y: r.minY + (CGFloat(row) + 0.1 + next() * 0.35) * h)
                p.move(to: a)
                p.addLine(to: snow ? CGPoint(x: a.x + 0.01, y: a.y) : CGPoint(x: a.x - length * 0.25, y: a.y + length))
            }
        }
        return p
    }
}

/// Each step brings a new sheet in from the top and pushes the old one out at the bottom.
struct Falling: View {
    var sky: Sky
    var step: Int
    var count: Int
    var color: Color
    var width: CGFloat

    var body: some View {
        ZStack {
            Drops(snow: sky == .snow, count: count, seed: step % 1000)
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .id(step)
                .transition(.push(from: .top))
        }
        .animation(.linear(duration: 2), value: step)
        .clipped()
    }
}

extension Sky {
    var falls: Bool { [.drizzle, .rain, .snow, .storm].contains(self) }
}

/// The picture of the weather, 1.5 times as wide as high.
struct WeatherFigure: View {
    var sky: Sky
    var day: Bool
    var step: Int
    var height: CGFloat
    var moon: Double
    var south: Bool

    private var side: CGFloat { step.isMultiple(of: 2) ? 1 : -1 }
    private var ease: Animation { .easeInOut(duration: 2) }

    var body: some View {
        ZStack {
            switch sky {
            case .clear:
                light(height * 0.9)
            case .partly:
                light(height * 0.62).offset(x: height * 0.32, y: -height * 0.18)
                cloud(height * 0.66).offset(y: height * 0.14)
            case .cloud:
                cloud(height * 0.5, opacity: 0.55).offset(x: height * 0.3 - side * height * 0.12, y: -height * 0.2)
                cloud(height * 0.76).offset(y: height * 0.08)
            case .fog:
                cloud(height * 0.6).offset(y: -height * 0.16)
                ForEach(0..<2, id: \.self) { i in
                    Capsule().fill(.white).frame(width: height * 0.8, height: height * 0.07)
                        .offset(x: (i == 0 ? side : -side) * height * 0.1, y: height * (0.26 + 0.16 * CGFloat(i)))
                }
            case .drizzle, .rain, .snow, .storm:
                Falling(sky: sky, step: step, count: sky == .drizzle ? 3 : 7, color: sky == .snow ? .white : .water, width: height * (sky == .snow ? 0.08 : 0.05))
                    .frame(width: height * 0.8, height: height * 0.42)
                    .offset(y: height * 0.29)
                cloud(height * 0.6).offset(y: -height * 0.16)
                if sky == .storm {
                    Image(systemName: "bolt.fill").font(.system(size: height * 0.42)).foregroundStyle(Color.sun)
                        .id(step).transition(.scale.combined(with: .opacity))
                        .offset(y: height * 0.2)
                }
            }
        }
        .frame(width: height * 1.5, height: height)
        .animation(ease, value: step)
        .accessibilityElement()
        .accessibilityLabel(sky.word)
    }

    @ViewBuilder private func light(_ size: CGFloat) -> some View {
        if day {
            Image(systemName: "sun.max.fill")
                .resizable().scaledToFit()
                .frame(width: size, height: size)
                .foregroundStyle(Color.sun)
                // 8 rays: 45 degrees look the same when the turn is over
                .rotationEffect(.degrees(Double(step % 8000) * 45))
        } else {
            MoonDisc(angle: moon, south: south, size: size * 0.9).rotationEffect(.degrees(Double(side) * 5))
        }
    }

    private func cloud(_ size: CGFloat, opacity: Double = 1) -> some View {
        Image(systemName: "cloud.fill")
            .resizable().scaledToFit()
            .frame(height: size)
            .foregroundStyle(.white.opacity(opacity))
            .offset(x: side * height * 0.05)
    }
}
