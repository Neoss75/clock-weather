import SwiftUI

// WidgetKit plays no endless animation. It animates the way from one entry to the next, for 2 seconds at most.
// The entries are a minute apart, so the weather moves once a minute, together with the clock.

/// Flakes under the small cloud, the same for the same seed.
struct Drops: Shape {
    var count: Int
    var seed: Int

    func path(in r: CGRect) -> Path {
        var p = Path(), dice = Dice(seed)
        guard r.width > 0, r.height > 0 else { return p }
        let cols = max(2, Int((CGFloat(count) * r.width / r.height).squareRoot().rounded())), rows = max(1, (count + cols - 1) / cols)
        let w: CGFloat = r.width / CGFloat(cols), h: CGFloat = r.height / CGFloat(rows)
        for row in 0..<rows {
            for col in 0..<cols {
                let a = CGPoint(x: r.minX + (CGFloat(col) + 0.3 + dice.roll() * 0.4) * w, y: r.minY + (CGFloat(row) + 0.1 + dice.roll() * 0.5) * h)
                p.move(to: a)
                p.addLine(to: CGPoint(x: a.x + 0.01, y: a.y))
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
    /// Near and far drops; the small picture of the weather has one sheet.
    var deep = false

    var body: some View {
        ZStack {
            if sky == .snow {
                // the ZStack holds the old sheet while it goes and the new one while it comes
                ZStack {
                    Drops(count: count, seed: step % 1000)
                        .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                        .id(step)
                        .transition(.push(from: .top))
                }
                .animation(.linear(duration: 2), value: step)
            } else {
                ForEach(0..<sheets.count, id: \.self) { i in
                    let s = sheets[i]
                    ZStack {
                        Streaks(count: s.count, seed: step % 1000 * 3 + i, length: s.length, width: s.width, whole: !deep)
                            .fill(color.opacity(s.opacity))
                            .id(step)
                            .transition(.push(from: .top))
                    }
                    .animation(.linear(duration: s.seconds), value: step)
                }
            }
        }
        .clipped()
    }

    /// Far drops are small, pale and slow, near ones large and fast.
    private var sheets: [(count: Int, length: CGFloat, width: CGFloat, opacity: Double, seconds: Double)] {
        if !deep { return [(count, width * 3.2, width * 1.4, 1, 2)] }
        if sky == .drizzle { return [(count * 2, 6, 1, 0.9, 2), (count, 9, 1.4, 1, 1.7)] }
        return [(count * 2, 10, 1.1, 0.8, 2), (count, 18, 1.9, 1, 1.6), (max(2, count / 3), 30, 3, 1.1, 1.2)]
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
                cloud(height * 0.5, tone: 0x9AA6BA).offset(x: height * 0.3 - side * height * 0.12, y: -height * 0.2)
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
            ZStack {
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD36B).opacity(0.75), Color(hex: 0xFFC145).opacity(0.25), Color(hex: 0xFFC145).opacity(0)], center: .center, startRadius: size * 0.26, endRadius: size * 0.68))
                    .frame(width: size * 1.36, height: size * 1.36)
                Image("beams").renderingMode(.template).resizable().foregroundStyle(Color(hex: 0xFFF1C4)).frame(width: size * 2.4, height: size * 2.4)
                    .rotationEffect(.degrees(Double(step % 8000) * 20))
                Circle().fill(RadialGradient(colors: [.white, Color(hex: 0xFFF6D2), Color(hex: 0xFFDC73)], center: .center, startRadius: size * 0.08, endRadius: size * 0.34))
                    .frame(width: size * 0.64, height: size * 0.64)
            }
        } else {
            MoonDisc(angle: moon, south: south, size: size * 0.9).rotationEffect(.degrees(Double(side) * 5))
        }
    }

    /// Grey when it brings rain, a little blue at night.
    private var tone: UInt32 {
        switch sky {
        case .rain: 0xC2CBDA
        case .storm: 0xA3ADC2
        case .drizzle, .cloud: 0xE2E7F0
        default: day ? 0xFFFFFF : 0xCBD4EE
        }
    }

    private func cloud(_ size: CGFloat, tone other: UInt32? = nil) -> some View {
        // the cloud fills about 0.8 x 0.6 of its picture
        Image("cumulus")
            .resizable()
            .frame(width: size * 2.05, height: size * 1.367)
            .colorMultiply(Color(hex: other ?? tone))
            .offset(x: side * height * 0.05)
    }
}
