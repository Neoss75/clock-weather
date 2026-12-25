import SwiftUI
import WidgetKit

private let soft = Color.white.opacity(0.8)

/// The digits as large as the room lets them be.
struct BigTime: View {
    let m: ClockModel
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        GeometryReader { g in
            // digits are about 0.72 of the font size high; the rest of the line is empty and may stick out
            let size = min(g.size.width / m.face.ratio, g.size.height / 0.74)
            ZStack {
                if let line, mode == .fullColor { outline(line, size, g.size) }
                digits(size, g.size).foregroundStyle(m.ink.color.opacity(m.solid)).widgetAccentable()
            }
            .modifier(DigitShadow(shade: mode == .fullColor ? m.shade : .none))
            .frame(width: g.size.width, height: g.size.height)
        }
        .animation(.easeInOut(duration: 0.6), value: m.step)
    }

    private var line: Color? {
        switch m.edge {
        case .none: nil
        case .dark: Color(hex: 0x0A1020)
        case .light: .white
        case .same: m.ink.color
        }
    }

    private func digits(_ size: CGFloat, _ room: CGSize) -> some View {
        Text(m.time)
            .font(m.face.font(size))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText())
            .frame(width: room.width, height: size * 1.3, alignment: .leading)
    }

    /// SwiftUI draws no line around letters. So the digits are laid 12 times in a small circle and the digits themselves
    /// are cut out of that: only the line is left, and see-through digits stay see-through.
    private func outline(_ color: Color, _ size: CGFloat, _ room: CGSize) -> some View {
        let r = min(2, max(1, size * 0.018))
        return ZStack {
            ForEach(0..<12, id: \.self) { i in
                let a = Double(i) * .pi / 6
                digits(size, room).foregroundStyle(color).offset(x: r * cos(a), y: r * sin(a))
            }
            digits(size, room).foregroundStyle(.black).blendMode(.destinationOut)
        }
        .compositingGroup()
        .accessibilityHidden(true)
    }
}

private struct DigitShadow: ViewModifier {
    let shade: Shade

    @ViewBuilder func body(content: Content) -> some View {
        switch shade {
        case .none: content
        case .soft: content.compositingGroup().shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        case .strong: content.compositingGroup().shadow(color: .black.opacity(0.65), radius: 5, x: 2, y: 4)
        }
    }
}

/// No number: since iOS 17 an app gets the level in steps of 5 %, so it would differ from the status bar.
struct BatteryBar: View {
    let battery: Battery

    private var color: Color { battery.charging ? .green : battery.level <= 0.2 ? Color(hex: 0xFF6B5E) : .white }

    var body: some View {
        HStack(spacing: 6) {
            if battery.charging { Image(systemName: "bolt.fill").font(.system(size: 11)).foregroundStyle(color) }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule().fill(color).frame(width: max(g.size.height, g.size.width * battery.level))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement()
        .accessibilityLabel("Заряд примерно \(Int((battery.level * 100).rounded())) процентов" + (battery.charging ? ", заряжается" : ""))
    }
}

struct AlarmLabel: View {
    let date: Date?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: date == nil ? "bell.slash" : "alarm.fill").font(.system(size: 12))
            if let date { Text(ClockModel.clock(date)).font(.system(size: 13, weight: .semibold)) }
        }
        .foregroundStyle(date == nil ? soft : .white)
        .fixedSize()
        .accessibilityElement()
        .accessibilityLabel(date.map { "Будильник на " + ClockModel.clock($0) } ?? "Будильник выключен")
    }
}

/// The battery and the alarm in 1 line.
struct StatusLine: View {
    let m: ClockModel

    var body: some View {
        HStack(spacing: 10) {
            if m.showsBattery, let b = m.battery { BatteryBar(battery: b) } else { Spacer(minLength: 0) }
            if m.showsAlarm { AlarmLabel(date: m.alarm) }
        }
        .frame(height: 16)
    }
}

/// The whole widget without its ground. The margins are its own, so that rain can fall from edge to edge.
struct ClockWidgetView: View {
    let m: ClockModel
    let family: WidgetFamily

    private var temp: String { m.hour.map { degrees($0.temp) } ?? "—" }
    /// The large widget lists the hours of the place, so there the word goes by them too.
    private var word: String { m.hour != nil ? m.words(zone: family == .systemLarge ? m.weather?.timeZone ?? .current : .current) : m.hasPlace ? "Нет данных" : "Где вы?" }

    var body: some View {
        ZStack {
            if m.hour != nil { Scenery(sky: m.sky, day: m.isDay, glow: m.sun?.glow ?? 0, step: m.step, family: family) }
            if m.hour != nil, m.sky.falls {
                Falling(sky: m.sky, step: m.step, count: family == .systemLarge ? 48 : family == .systemMedium ? 24 : 12, color: .white.opacity(0.13), width: m.sky == .snow ? 5 : 2)
            }
            Group {
                switch family {
                case .systemSmall: small
                case .systemLarge: large
                default: head
                }
            }
            .padding(16)
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(temp).font(.system(size: 20, weight: .bold))
                    Text(word).font(.system(size: 13, weight: .semibold)).minimumScaleFactor(0.7)
                }
                .lineLimit(1)
                .foregroundStyle(.white)
                Spacer(minLength: 0)
                WeatherFigure(sky: m.sky, day: m.isDay, step: m.step, height: 40, moon: m.moon, south: m.south)
            }
            BigTime(m: m)
            StatusLine(m: m)
        }
    }

    private var head: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                BigTime(m: m)
                StatusLine(m: m)
            }
            // the figure, the temperature and the words with equal gaps between them
            VStack(spacing: 0) {
                WeatherFigure(sky: m.sky, day: m.isDay, step: m.step, height: 44, moon: m.moon, south: m.south)
                Spacer(minLength: 0)
                Text(temp).font(.system(size: 32, weight: .semibold)).foregroundStyle(.white).contentTransition(.numericText())
                    .frame(height: 32)
                Spacer(minLength: 0)
                VStack(spacing: 1) {
                    Text(word).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    Text(ClockModel.say(m.date, "EE, d MMM").replacingOccurrences(of: ".", with: "")).font(.system(size: 13)).foregroundStyle(soft)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: 78)
        }
    }

    private var large: some View {
        VStack(spacing: 14) {
            head.frame(height: 128)
            if let w = m.weather, m.hour != nil {
                HStack(spacing: 0) {
                    ForEach(w.hours(after: m.date, count: 6), id: \.date) { h in
                        VStack(spacing: 5) {
                            Text(ClockModel.clock(h.date, zone: w.timeZone)).foregroundStyle(soft)
                            symbol(h.sky, h.day)
                            Text(degrees(h.temp)).fontWeight(.semibold).foregroundStyle(.white)
                        }
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(w.days(from: m.date, count: 3), id: \.date) { d in
                        HStack {
                            Text(ClockModel.say(d.date, "EEEE", zone: w.timeZone).capitalized).fontWeight(.semibold).foregroundStyle(.white)
                            Spacer()
                            symbol(d.sky, true)
                            Text(degrees(d.low)).foregroundStyle(soft).frame(width: 42, alignment: .trailing)
                            Text(degrees(d.high)).fontWeight(.semibold).foregroundStyle(.white).frame(width: 42, alignment: .trailing)
                        }
                        .font(.system(size: 15))
                        .frame(maxHeight: .infinity)
                    }
                }
                Text(w.place.name).font(.system(size: 13)).foregroundStyle(soft).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Spacer()
                Text(m.hasPlace ? "Погода появится, когда будет интернет" : "Откройте «Часы-погода» и выберите город").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).multilineTextAlignment(.center)
                Spacer()
            }
        }
    }

    private func symbol(_ sky: Sky, _ day: Bool) -> some View {
        Image(systemName: sky.symbol(day: day)).symbolRenderingMode(.multicolor).font(.system(size: 16)).frame(width: 28, height: 20).accessibilityLabel(sky.word)
    }
}

struct Ground: View {
    let m: ClockModel
    var body: some View {
        LinearGradient(colors: m.sky.ground(day: m.isDay, sun: m.sun), startPoint: .top, endPoint: .bottom)
    }
}
