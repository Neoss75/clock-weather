import BackgroundTasks
import UserNotifications

/// Notifications about rain and frost. They are planned from the saved forecast each time the app opens,
/// and in the background when iOS lets it: nothing is sent from any server.
enum Alerts {
    static let task = "com.neoss75.clock.refresh"

    struct Note { var id: String; var date: Date; var title: String; var text: String }

    static func allowed() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func plan(_ s: Store.Settings, _ weather: Weather?) async {
        let center = UNUserNotificationCenter.current()
        // rain and frost only: AlarmKit has notifications of its own
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("rain-") || $0.hasPrefix("frost-") }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard let weather, s.rainNotes || s.frostNotes else { return }
        for n in notes(s, weather, now: .now) {
            let c = UNMutableNotificationContent()
            c.title = n.title
            c.body = n.text
            c.sound = .default
            let at = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: n.date)
            try? await center.add(UNNotificationRequest(identifier: n.id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: false)))
        }
    }

    /// For the next 2 days; further off the hour of the rain is a guess.
    static func notes(_ s: Store.Settings, _ w: Weather, now: Date, calendar: Calendar = .current) -> [Note] {
        var all: [Note] = []
        let end = now.addingTimeInterval(48 * 3600)
        if s.rainNotes {
            for (before, h) in zip(w.hours, w.hours.dropFirst()) where h.sky.falls && !before.sky.falls && h.date < end {
                let at = h.date.addingTimeInterval(-3600)
                // not at night
                guard at > now, (7..<22).contains(calendar.component(.hour, from: at)) else { continue }
                let what = switch h.sky { case .snow: "снег"; case .storm: "гроза"; case .drizzle: "морось"; default: "дождь" }
                all.append(Note(id: "rain-\(Int(h.date.timeIntervalSince1970))", date: at, title: "Через час \(what)",
                                text: "\(w.place.short): с \(ClockModel.clock(h.date)), \(degrees(h.temp))"))
            }
        }
        if s.frostNotes {
            for day in 0..<2 {
                guard let evening = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now.addingTimeInterval(Double(day) * 86400)), evening > now else { continue }
                let night = w.hours.filter { $0.date >= evening && $0.date <= evening.addingTimeInterval(12 * 3600) }
                guard let cold = night.min(by: { $0.temp < $1.temp }), cold.temp.rounded() <= limit(s) else { continue }
                all.append(Note(id: "frost-\(Int(evening.timeIntervalSince1970))", date: evening, title: "Ночью мороз \(degrees(cold.temp))",
                                text: "\(w.place.short): холоднее всего около \(ClockModel.clock(cold.date))"))
            }
        }
        return all
    }

    /// The setting is in °C, the forecast in the degrees of the iPhone.
    private static func limit(_ s: Store.Settings) -> Double {
        let c = Double(s.frostFrom)
        return Weather.imperial ? c * 9 / 5 + 32 : c
    }

    static func askForBackground() {
        let r = BGAppRefreshTaskRequest(identifier: task)
        r.earliestBeginDate = Date(timeIntervalSinceNow: 3 * 3600)
        try? BGTaskScheduler.shared.submit(r)
    }

    static func inBackground() async {
        askForBackground()
        let s = Store.settings
        guard let p = s.place, s.rainNotes || s.frostNotes else { return }
        await plan(s, await WeatherService.current(for: p))
    }
}
