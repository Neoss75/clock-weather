import SwiftUI
import WidgetKit

/// After the rain, when the sun is out.
struct Rainbow: View {
    var family: WidgetFamily

    /// From violet inside to red outside, pale at both edges. The sky under a rainbow is a little brighter.
    private static let bands: [Gradient.Stop] = {
        let colors: [UInt32] = [0x8A5BD6, 0x4F7BEA, 0x3FC1D8, 0x5FD07A, 0xF5E05A, 0xF7A145, 0xEF5B4D], inner = 0.85
        var all: [Gradient.Stop] = [.init(color: .white.opacity(0.05), location: 0), .init(color: .white.opacity(0.09), location: inner)]
        for (i, c) in colors.enumerated() {
            all.append(.init(color: Color(hex: c).opacity(0.36), location: inner + (1 - inner) * Double(i + 1) / 9))
        }
        all.append(.init(color: Color(hex: 0xEF5B4D).opacity(0), location: 1))
        return all
    }()

    var body: some View {
        GeometryReader { g in
            let s = g.size, h: CGFloat = min(s.height, 176), r: CGFloat = h * 1.02
            Circle()
                .fill(RadialGradient(stops: Self.bands, center: .center, startRadius: 0, endRadius: r))
                .frame(width: r * 2, height: r * 2)
                // it stands on the ground: gone towards the lower edge, where the small words are
                .position(x: s.width * (family == .systemSmall ? 0.5 : 0.36), y: h * 1.12)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: Double(h * 0.5 / max(s.height, 1))), .init(color: .clear, location: Double(h * 0.84 / max(s.height, 1)))],
                                     startPoint: .top, endPoint: .bottom))
        }
        .accessibilityHidden(true)
    }
}

/// A shooting star in some minutes of a clear night.
struct Meteor: View {
    var step: Int
    var family: WidgetFamily

    static func falls(_ step: Int) -> Bool { step % 7 == 3 }

    var body: some View {
        GeometryReader { g in
            let s = g.size, h: CGFloat = min(s.height, 176), small = family == .systemSmall
            let n = CGFloat(step / 7 % 5) / 4, length: CGFloat = small ? 46 : 78
            let x: CGFloat = s.width * (small ? 0.56 : 0.16 + 0.42 * n), y: CGFloat = h * (small ? 0.42 : 0.13 + 0.12 * (1 - n))
            ZStack {
                Capsule().fill(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.25), .white.opacity(0.95)], startPoint: .leading, endPoint: .trailing)).frame(width: length, height: 1.8)
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0.35), .white.opacity(0)], center: .center, startRadius: 0.8, endRadius: 5)).frame(width: 10, height: 10).offset(x: length / 2)
            }
            .rotationEffect(.degrees(24))
            .position(x: x, y: y)
        }
        .accessibilityHidden(true)
    }
}
