import SwiftUI
import WidgetKit

private let soft = Color.white.opacity(0.8)

struct AlarmLabel: View {
    let date: Date
    /// "Пн–Пт"; empty when it rings once.
    let days: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "alarm.fill").font(.system(size: 12))
            Text(ClockModel.clock(date)).font(.system(size: 13, weight: .semibold))
            if !days.isEmpty { Text(days).font(.system(size: 13)).foregroundStyle(soft) }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement()
        .accessibilityLabel("Будильник на " + ClockModel.clock(date) + (days.isEmpty ? "" : ", " + days))
    }
}

/// Below the digits: the alarm when it is on, and what is chosen in "Edit Widget". As much of it as there is room for.
struct BottomLine: View {
    let m: ClockModel
    let family: WidgetFamily

    private var kind: Line { m.hour == nil || (family == .systemLarge && m.line == .hours) ? .none : m.line }
    private var alarm: Date? { m.showsAlarm ? m.alarm : nil }

    var body: some View {
        if alarm != nil || kind != .none {
            ViewThatFits(in: .horizontal) {
                row(0)
                row(1)
                row(2)
                if let alarm { AlarmLabel(date: alarm, days: m.alarmDays) } else { extra(2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: kind == .hours ? 30 : 16)
        }
    }

    private func row(_ cut: Int) -> some View {
        HStack(spacing: 14) {
            if let alarm { AlarmLabel(date: alarm, days: m.alarmDays) }
            extra(cut)
        }
        .fixedSize()
    }

    /// `cut`: 0 = all, 2 = the least.
    @ViewBuilder private func extra(_ cut: Int) -> some View {
        switch kind {
        case .none: EmptyView()
        case .feels: feels(cut)
        case .hours: hours(5 - cut)
        case .sun: sun(cut)
        case .air: air(cut)
        }
    }

    @ViewBuilder private func feels(_ cut: Int) -> some View {
        if let h = m.hour, let t = h.feels {
            HStack(spacing: 10) {
                if cut == 0 { Text("Ощущается " + degrees(t)) } else { icon("thermometer.medium", degrees(t)) }
                if cut < 2, let w = h.wind { icon("wind", Self.speed(w)) }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .accessibilityElement()
            .accessibilityLabel("Ощущается как " + degrees(t) + (h.wind.map { ", ветер " + Self.speed($0) } ?? ""))
        }
    }

    static func speed(_ v: Double) -> String { "\(Int(v.rounded())) " + (Weather.imperial ? "миль/ч" : "м/с") }

    private func icon(_ name: String, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: name).font(.system(size: 12)).foregroundStyle(soft)
            Text(text)
        }
    }

    @ViewBuilder private func air(_ cut: Int) -> some View {
        if let h = m.hour, h.air != nil || h.uv != nil {
            HStack(spacing: 10) {
                if let a = h.air { icon("aqi.medium", (cut < 2 ? "Воздух " : "") + Self.quality(a)) }
                if let u = h.uv, cut == 0 || h.air == nil { icon("sun.max", "УФ \(Int(u.rounded()))") }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
        }
    }

    /// The words of the European index.
    static func quality(_ v: Double) -> String {
        switch v {
        case ..<20: "хороший"
        case ..<40: "нормальный"
        case ..<60: "средний"
        case ..<80: "плохой"
        case ..<100: "очень плохой"
        default: "опасный"
        }
    }

    /// Every third hour from the next one on.
    private func hours(_ count: Int) -> some View {
        let all = m.weather?.hours(after: m.date, count: count * 3) ?? []
        return HStack(spacing: 12) {
            ForEach(Array(stride(from: 0, to: all.count, by: 3)), id: \.self) { i in
                VStack(spacing: 1) {
                    Text(ClockModel.clock(all[i].date)).font(.system(size: 11)).foregroundStyle(soft)
                    HStack(spacing: 3) {
                        Image(systemName: all[i].sky.symbol(day: all[i].day)).symbolRenderingMode(.multicolor).font(.system(size: 11)).accessibilityLabel(all[i].sky.word)
                        Text(degrees(all[i].temp)).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    }
                    .frame(height: 16)
                }
            }
        }
    }

    @ViewBuilder private func sun(_ cut: Int) -> some View {
        if let d = m.today, let up = d.sunrise, let down = d.sunset {
            let next = m.date >= up && m.date < down
            HStack(spacing: 10) {
                if cut < 2 || !next { icon("sunrise.fill", (cut == 0 ? "Восход " : "") + ClockModel.clock(up)) }
                if cut < 2 || next { icon("sunset.fill", (cut == 0 ? "Закат " : "") + ClockModel.clock(down)) }
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .accessibilityElement()
            .accessibilityLabel("Восход в " + ClockModel.clock(up) + ", закат в " + ClockModel.clock(down))
        }
    }
}

/// The widgets of the Lock Screen.
struct LockView: View {
    let m: ClockModel
    let family: WidgetFamily

    private var temp: String { m.hour.map { degrees($0.temp) } ?? "—" }

    var body: some View {
        switch family {
        case .accessoryCircular:
            // where the temperature now is between the coldest and the warmest of the day
            let t = m.hour?.temp ?? 0, low = min(m.today?.low ?? t, t), high = max(m.today?.high ?? t, low + 1, t)
            Gauge(value: t, in: low...high) {
                Image(systemName: m.hour == nil ? "cloud" : m.sky.symbol(day: m.isDay))
            } currentValueLabel: {
                Text(temp)
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityElement()
            .accessibilityLabel(m.hour == nil ? "Погоды нет" : temp + ", " + m.sky.word)
        case .accessoryInline:
            Label(m.hour == nil ? "Погода" : temp + " " + m.words(), systemImage: m.hour == nil ? "cloud" : m.sky.symbol(day: m.isDay))
        default:
            VStack(alignment: .leading, spacing: 2) {
                Text(m.hour == nil ? "Погода" : temp + " " + m.words()).font(.system(size: 15, weight: .semibold))
                if m.showsAlarm, let a = m.alarm { AlarmLabel(date: a, days: m.alarmDays) }
            }
        }
    }
}
