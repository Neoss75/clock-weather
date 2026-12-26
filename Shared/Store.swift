import Foundation

/// Where the weather is asked for.
struct Place: Codable, Equatable {
    var name: String
    var latitude: Double
    var longitude: Double

    /// "Лондон" of "Лондон, Англия, Великобритания".
    var short: String { name.split(separator: ",").first.map(String.init) ?? name }
}

struct AlarmSetting: Codable, Equatable {
    var on = false
    var hour = 7
    var minute = 0
    /// Calendar weekdays, 1 = Sunday. Empty: rings once.
    var days: Set<Int> = []
    /// When a one-time alarm rings; after that moment it counts as off.
    var once: Date?

    /// The next ring after `now`, or nil when the alarm is off or has already rung.
    func next(after now: Date, calendar: Calendar = .current) -> Date? {
        guard on else { return nil }
        if days.isEmpty { return once.flatMap { $0 > now ? $0 : nil } }
        return days.compactMap {
            calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, weekday: $0), matchingPolicy: .nextTime)
        }.min()
    }

    /// "Пн–Пт", "Сб, Вс", "Каждый день"; empty when it rings once.
    var dayNames: String {
        // from Monday on
        let order = [2, 3, 4, 5, 6, 7, 1], names = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
        if order.allSatisfy(days.contains) { return "Каждый день" }
        var parts: [String] = [], i = 0
        while i < 7 {
            guard days.contains(order[i]) else { i += 1; continue }
            var end = i
            while end < 6, days.contains(order[end + 1]) { end += 1 }
            if end - i >= 2 { parts.append(names[i] + "–" + names[end]) } else { parts += names[i...end] }
            i = end + 1
        }
        return parts.joined(separator: ", ")
    }

    static func nextTime(hour: Int, minute: Int, after now: Date, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute), matchingPolicy: .nextTime)
    }
}

/// What the app and the widget share: files in the folder both of them can open (the app group).
/// The app writes "settings", either of them writes the weather.
enum Store {
    static let group = "group.com.neoss75.clock"

    struct Settings: Codable, Equatable {
        /// The main city: for the app, the notifications and the widgets without a city of their own.
        var place: Place?
        var alarm = AlarmSetting()
        // optional, all of these: files of older versions do not have them
        var others: [Place]?
        var rain: Bool?
        var frost: Bool?
        var frostLimit: Int?

        /// All cities, the names are unique.
        var places: [Place] {
            var all = others ?? []
            if let place, !all.contains(where: { $0.name == place.name }) { all.insert(place, at: 0) }
            return all
        }
        var rainNotes: Bool { rain ?? false }
        var frostNotes: Bool { frost ?? false }
        /// In °C.
        var frostFrom: Int { frostLimit ?? -10 }

        mutating func choose(_ p: Place) {
            var all = places
            if let i = all.firstIndex(where: { $0.name == p.name }) { all[i] = p } else { all.append(p) }
            others = all
            place = p
        }

        mutating func remove(_ p: Place) {
            var all = places
            all.removeAll { $0.name == p.name }
            others = all
            if place?.name == p.name { place = all.first }
        }
    }

    static var settings: Settings {
        get { read("settings") ?? Settings() }
        set { write(newValue, "settings") }
    }

    /// A file for each city.
    static func weather(for p: Place) -> Weather? {
        let w: Weather? = read(file(p))
        return w?.place == p ? w : nil
    }

    static func save(_ w: Weather) { write(w, file(w.place)) }
    static func forget(_ p: Place) { if let u = url(file(p)) { try? FileManager.default.removeItem(at: u) } }

    private static func file(_ p: Place) -> String { "weather-\(Int((p.latitude * 100).rounded()))-\(Int((p.longitude * 100).rounded()))" }

    private static func url(_ name: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(name + ".json")
    }

    private static func read<T: Decodable>(_ name: String) -> T? {
        guard let u = url(name), let data = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func write<T: Encodable>(_ value: T, _ name: String) {
        guard let u = url(name), let data = try? JSONEncoder().encode(value) else { return }
        // the widget also draws while the iPhone is locked
        try? data.write(to: u, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
