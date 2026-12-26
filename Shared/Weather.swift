import Foundation

enum Sky: String, Codable, CaseIterable {
    case clear, partly, cloud, fog, drizzle, rain, snow, storm

    /// WMO weather codes, as Open-Meteo sends them.
    init(code: Int) {
        switch code {
        case 0, 1: self = .clear
        case 2: self = .partly
        case 3: self = .cloud
        case 45, 48: self = .fog
        case 51...57: self = .drizzle
        case 71...77, 85, 86: self = .snow
        case 95...99: self = .storm
        case 61...67, 80...82: self = .rain
        default: self = .cloud
        }
    }

    var word: String {
        switch self {
        case .clear: "Ясно"
        case .partly: "Облачно"
        case .cloud: "Пасмурно"
        case .fog: "Туман"
        case .drizzle: "Морось"
        case .rain: "Дождь"
        case .snow: "Снег"
        case .storm: "Гроза"
        }
    }

    func symbol(day: Bool) -> String {
        switch self {
        case .clear: day ? "sun.max.fill" : "moon.fill"
        case .partly: day ? "cloud.sun.fill" : "cloud.moon.fill"
        case .cloud: "cloud.fill"
        case .fog: "cloud.fog.fill"
        case .drizzle: "cloud.drizzle.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "cloud.snow.fill"
        case .storm: "cloud.bolt.rain.fill"
        }
    }
}

struct Weather: Codable, Equatable {
    struct Hour: Codable, Equatable { var date: Date; var temp: Double; var sky: Sky; var day: Bool; var feels: Double?; var wind: Double?; var uv: Double?; var air: Double? }
    /// No sunrise and sunset: a polar day or night, or a file saved before they were asked for.
    struct Day: Codable, Equatable { var date: Date; var low: Double; var high: Double; var sky: Sky; var sunrise: Date?; var sunset: Date? }

    var place: Place
    var loaded: Date
    var zone: String
    var hours: [Hour]
    var days: [Day]

    static var imperial: Bool { Locale.current.measurementSystem == .us }

    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .current }

    /// The hour that is running at `date`; nil when the forecast is too old to cover it.
    func hour(at date: Date) -> Hour? {
        hours.last { $0.date <= date && date < $0.date.addingTimeInterval(3600) }
    }

    func hours(after date: Date, count: Int) -> [Hour] { Array(hours.filter { $0.date > date }.prefix(count)) }
    func days(from date: Date, count: Int) -> [Day] { Array(days.filter { $0.date.addingTimeInterval(86400) > date }.prefix(count)) }
}

func degrees(_ v: Double) -> String {
    let n = Int(v.rounded())
    return (n < 0 ? "−\(-n)" : "\(n)") + "°"
}

/// Open-Meteo: no key, no account. Coordinates are rounded to about 1 km.
enum WeatherService {
    private struct Forecast: Decodable {
        struct Hourly: Decodable { let time: [Double]; let temperature_2m: [Double?]; let weather_code: [Int?]; let is_day: [Int?]; let apparent_temperature: [Double?]; let wind_speed_10m: [Double?]; let uv_index: [Double?] }
        struct Daily: Decodable { let time: [Double]; let temperature_2m_max: [Double?]; let temperature_2m_min: [Double?]; let weather_code: [Int?]; let sunrise: [Double?]; let sunset: [Double?] }
        let timezone: String
        let hourly: Hourly
        let daily: Daily
    }

    private struct Cities: Decodable {
        struct City: Decodable { let name: String; let latitude: Double; let longitude: Double; let country: String?; let admin1: String? }
        let results: [City]?
    }

    /// The saved forecast while it is fresh, else a new one, else whatever is saved for this place.
    static func current(for place: Place, maxAge: TimeInterval = 25 * 60) async -> Weather? {
        let saved = Store.weather(for: place)
        if let saved, abs(saved.loaded.timeIntervalSinceNow) < maxAge { return saved }
        guard let fresh = try? await load(place) else { return saved }
        Store.save(fresh)
        return fresh
    }

    static func load(_ place: Place) async throws -> Weather {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: rounded(place.latitude)),
            .init(name: "longitude", value: rounded(place.longitude)),
            .init(name: "hourly", value: "temperature_2m,weather_code,is_day,apparent_temperature,wind_speed_10m,uv_index"),
            .init(name: "daily", value: "temperature_2m_max,temperature_2m_min,weather_code,sunrise,sunset"),
            // a week and 1 day: a forecast saved before midnight still has 7 days after it
            .init(name: "forecast_days", value: "8"),
            .init(name: "timezone", value: "auto"),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "temperature_unit", value: Weather.imperial ? "fahrenheit" : "celsius"),
            .init(name: "wind_speed_unit", value: Weather.imperial ? "mph" : "ms"),
        ]
        async let air = airQuality(place)
        let f: Forecast = try await get(c.url!)
        let clean = await air
        let hours = f.hourly.time.indices.compactMap { i -> Weather.Hour? in
            guard let t = f.hourly.temperature_2m[i], let code = f.hourly.weather_code[i] else { return nil }
            return .init(date: Date(timeIntervalSince1970: f.hourly.time[i]), temp: t, sky: Sky(code: code), day: f.hourly.is_day[i] != 0,
                         feels: f.hourly.apparent_temperature[i], wind: f.hourly.wind_speed_10m[i],
                         uv: f.hourly.uv_index[i], air: clean[f.hourly.time[i]])
        }
        let days = f.daily.time.indices.compactMap { i -> Weather.Day? in
            guard let lo = f.daily.temperature_2m_min[i], let hi = f.daily.temperature_2m_max[i], let code = f.daily.weather_code[i] else { return nil }
            var day = Weather.Day(date: Date(timeIntervalSince1970: f.daily.time[i]), low: lo, high: hi, sky: Sky(code: code))
            // Open-Meteo sends a polar night as a day of 0 hours and a polar day as one of 24
            if let up = f.daily.sunrise[i], let down = f.daily.sunset[i], down - up > 60, down - up < 86000 {
                day.sunrise = Date(timeIntervalSince1970: up)
                day.sunset = Date(timeIntervalSince1970: down)
            }
            return day
        }
        return Weather(place: place, loaded: Date(), zone: f.timezone, hours: hours, days: days)
    }

    /// The European index by the hour. Without it the rest of the forecast is still good.
    private static func airQuality(_ place: Place) async -> [Double: Double] {
        struct Air: Decodable {
            struct Hourly: Decodable { let time: [Double]; let european_aqi: [Double?] }
            let hourly: Hourly
        }
        var c = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        c.queryItems = [.init(name: "latitude", value: rounded(place.latitude)), .init(name: "longitude", value: rounded(place.longitude)), .init(name: "hourly", value: "european_aqi"),
                        .init(name: "forecast_days", value: "3"), .init(name: "timezone", value: "auto"), .init(name: "timeformat", value: "unixtime")]
        guard let a: Air = try? await get(c.url!) else { return [:] }
        return Dictionary(zip(a.hourly.time, a.hourly.european_aqi).compactMap { t, v in v.map { (t, $0) } }, uniquingKeysWith: { x, _ in x })
    }

    static func cities(named text: String) async throws -> [Place] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: text), .init(name: "count", value: "8"), .init(name: "language", value: "ru")]
        let r: Cities = try await get(c.url!)
        return (r.results ?? []).map { city in
            var parts = [city.name]
            for p in [city.admin1, city.country] { if let p, !parts.contains(p) { parts.append(p) } }
            return Place(name: parts.joined(separator: ", "), latitude: city.latitude, longitude: city.longitude)
        }
    }

    private static func rounded(_ v: Double) -> String { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), v) }

    private static func get<T: Decodable>(_ url: URL) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 12))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
