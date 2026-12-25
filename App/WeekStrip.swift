import SwiftUI

/// Seven days side by side: the day, its weather, the warmest and the coldest.
struct WeekStrip: View {
    let weather: Weather
    let now: Date

    var body: some View {
        let days = weather.days(from: now, count: 7)
        HStack(spacing: 2) {
            ForEach(Array(days.enumerated()), id: \.element.date) { i, d in
                VStack(spacing: 6) {
                    Text(ClockModel.say(d.date, "EE", zone: weather.timeZone).capitalized)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isWeekend(d.date) ? Color.sun : .primary)
                    Text(ClockModel.say(d.date, "d", zone: weather.timeZone)).font(.system(size: 12)).foregroundStyle(.secondary)
                    Image(systemName: d.sky.symbol(day: true)).symbolRenderingMode(.multicolor).font(.system(size: 19)).frame(height: 26)
                    Text(degrees(d.high)).font(.system(size: 15, weight: .semibold))
                    Text(degrees(d.low)).font(.system(size: 14)).foregroundStyle(.secondary)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                // the first day is today
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(i == 0 ? 0.12 : 0)))
                .accessibilityElement()
                .accessibilityLabel("\(i == 0 ? "Сегодня" : ClockModel.say(d.date, "EEEE, d MMMM", zone: weather.timeZone)): \(d.sky.word), днём \(degrees(d.high)), ночью \(degrees(d.low))")
            }
        }
    }

    private func isWeekend(_ date: Date) -> Bool {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = weather.timeZone
        return [1, 7].contains(c.component(.weekday, from: date))
    }
}
