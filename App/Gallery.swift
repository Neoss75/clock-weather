#if DEBUG
import SwiftUI
import WidgetKit

/// Every kind of weather and every typeface with made-up numbers, for the screenshots of the check.
struct Gallery: View {
    private let page = UserDefaults.standard.integer(forKey: "page")

    private func model(_ sky: Sky, day: Bool, face: Face = .thin, first: Double = -4) -> ClockModel {
        let start = Calendar.current.dateInterval(of: .hour, for: .now)!.start, midnight = Calendar.current.startOfDay(for: .now)
        let place = Place(name: "Пример, Страна", latitude: 0, longitude: 0)
        let w = Weather(place: place, loaded: .now, zone: TimeZone.current.identifier,
                        hours: (0..<12).map { .init(date: start.addingTimeInterval(Double($0) * 3600), temp: Double($0) + first, sky: sky, day: day, feels: Double($0) + first - 5, wind: 5, uv: 3, air: 18) },
                        days: (0..<5).map { .init(date: midnight.addingTimeInterval(Double($0) * 86400), low: Double($0) - 12, high: Double($0) + 1, sky: Sky.allCases[$0]) })
        let date = Calendar.current.dateInterval(of: .minute, for: .now)!.start
        var m = ClockModel(date: date, weather: w, alarm: Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: .now), hasPlace: true, face: face)
        // the lights have a page of their own
        m.festive = false
        return m
    }

    private func tinted(_ sky: Sky, day: Bool, ink: Ink, solid: Double, face: Face = .thin, edge: Edge = .none, shade: Shade = .none) -> ClockModel {
        var m = model(sky, day: day)
        m.ink = ink
        m.solid = solid
        m.face = face
        m.edge = edge
        m.shade = shade
        return m
    }

    /// So many minutes after sunrise or sunset; less than 0: before it.
    private func low(_ sky: Sky, rising: Bool, after minutes: Double) -> ClockModel {
        var m = model(sky, day: true)
        let event = m.date.addingTimeInterval(-minutes * 60)
        m.weather?.days[0].sunrise = rising ? event : event.addingTimeInterval(-8 * 3600)
        m.weather?.days[0].sunset = rising ? event.addingTimeInterval(8 * 3600) : event
        return m
    }

    private func moon(_ angle: Double, _ sky: Sky = .clear) -> ClockModel {
        var m = model(sky, day: false)
        m.moonAngle = angle
        return m
    }

    private func with(_ m: ClockModel, days: Set<Int> = [], alarm: Bool = true, line: Line = .none, range: Bool = false, festive: Bool = false, ink: Ink = .white) -> ClockModel {
        var m = m, a = AlarmSetting()
        a.days = days
        m.alarmDays = a.dayNames
        if !alarm { m.alarm = nil }
        m.line = line
        m.showsRange = range
        m.festive = festive
        m.ink = ink
        if line == .sun {
            m.weather?.days[0].sunrise = Calendar.current.date(bySettingHour: 8, minute: 5, second: 0, of: .now)
            m.weather?.days[0].sunset = Calendar.current.date(bySettingHour: 15, minute: 54, second: 0, of: .now)
        }
        return m
    }

    private func later(_ m: ClockModel, _ minutes: Double) -> ClockModel {
        var m = m
        m.date += minutes * 60
        return m
    }

    private func bow(_ sky: Sky) -> ClockModel {
        var m = model(sky, day: true, first: 14)
        if var w = m.weather {
            w.hours.insert(.init(date: w.hours[0].date.addingTimeInterval(-3600), temp: 13, sky: .rain, day: true), at: 0)
            m.weather = w
        }
        return m
    }

    /// The next minute with a shooting star, or one later than that.
    private func star(_ more: Int) -> ClockModel {
        var m = model(.clear, day: false)
        while !Meteor.falls(m.step) { m.date += 60 }
        m.date += Double(more) * 420
        return m
    }

    private func named(_ m: ClockModel) -> ClockModel {
        var m = m
        m.city = "Лондон"
        return m
    }

    private func coated(_ i: Int, face: Face, day: Bool = false, ink: Ink = .white, solid: Double = 1, edge: Edge = .none) -> ClockModel {
        var m = model([.partly, .clear, .rain, .snow][i], day: day, face: face, first: [-4, -14, 8, -2][i])
        m.ink = ink
        m.solid = solid
        m.edge = edge
        return m
    }

    private func quiet(_ m: ClockModel) -> ClockModel {
        var m = m
        m.showsAlarm = false
        return m
    }

    /// Dry now, something falls in 3 hours.
    private func soon(_ sky: Sky, _ next: Sky, day: Bool) -> ClockModel {
        var m = model(sky, day: day)
        for i in 3..<12 { m.weather?.hours[i].sky = next }
        return m
    }

    private func card(_ m: ClockModel, _ f: WidgetFamily, _ size: CGSize? = nil) -> some View {
        ClockWidgetView(m: m, family: f)
            .frame(width: size?.width ?? (f == .systemSmall ? 170 : 364), height: size?.height ?? (f == .systemLarge ? 382 : 170))
            .background(Ground(m: m))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    var body: some View {
        VStack(spacing: 8) {
            switch page {
            case 0: ForEach([Sky.clear, .partly, .cloud, .fog], id: \.self) { card(model($0, day: true), .systemMedium) }
            case 1: ForEach([Sky.rain, .snow, .storm, .clear], id: \.self) { card(model($0, day: false), .systemMedium) }
            case 2: ForEach([Face.bold, .narrow, .regular, .rounded], id: \.self) { card(model(.partly, day: false, face: $0), .systemMedium) }
            case 3: ForEach([Face.serif, .mono], id: \.self) { card(model(.drizzle, day: true, face: $0), .systemMedium) }
                HStack(spacing: 8) { card(model(.snow, day: true), .systemSmall); card(model(.clear, day: true, face: .narrow), .systemSmall) }
            case 5: // the widget of smaller iPhones, with the widest temperature
                card(model(.cloud, day: false, face: .rounded, first: 1), .systemMedium, CGSize(width: 345, height: 161))
                card(model(.cloud, day: false, face: .serif, first: -14), .systemMedium, CGSize(width: 345, height: 161))
                card(model(.partly, day: true, face: .rounded, first: -14), .systemMedium, CGSize(width: 329, height: 155))
                card(model(.snow, day: true, face: .thin, first: 28), .systemMedium, CGSize(width: 329, height: 155))
            case 6:
                card(model(.clear, day: false), .systemLarge)
                HStack(spacing: 8) { card(model(.clear, day: false, face: .rounded), .systemSmall); card(model(.storm, day: false), .systemSmall) }
                card(model(.clear, day: true, face: .rounded, first: 24), .systemMedium)
            case 7: // every colour, on the brightest grounds and on others
                let skies: [(Sky, Bool)] = [(.clear, true), (.snow, true), (.fog, true), (.cloud, true)]
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(0..<2, id: \.self) { col in card(tinted(skies[row].0, day: skies[row].1, ink: Ink.allCases[row * 2 + col], solid: 1), .systemSmall) }
                    }
                }
            case 8: // each step of see-through
                card(tinted(.clear, day: false, ink: .yellow, solid: 0.8), .systemMedium)
                card(tinted(.clear, day: true, ink: .white, solid: 0.65), .systemMedium)
                card(tinted(.snow, day: true, ink: .mint, solid: 0.5), .systemMedium)
                card(tinted(.cloud, day: false, ink: .white, solid: 0.5), .systemMedium)
            case 9: // lines around the digits and shadows
                card(tinted(.clear, day: true, ink: .white, solid: 1, face: .bold, edge: .dark, shade: .soft), .systemMedium)
                card(tinted(.clear, day: false, ink: .yellow, solid: 0.5, face: .rounded, edge: .same), .systemMedium)
                card(tinted(.partly, day: true, ink: .white, solid: 1, face: .thin, shade: .strong), .systemMedium)
                HStack(spacing: 8) {
                    card(tinted(.snow, day: true, ink: .sky, solid: 0.65, face: .serif, edge: .light, shade: .soft), .systemSmall)
                    card(tinted(.rain, day: false, ink: .coral, solid: 1, face: .mono, edge: .dark, shade: .strong), .systemSmall)
                }
            case 10: // dawn and dusk
                card(low(.clear, rising: true, after: -20), .systemMedium)
                card(low(.clear, rising: true, after: 5), .systemMedium)
                card(low(.partly, rising: false, after: -3), .systemMedium)
                card(low(.clear, rising: false, after: 20), .systemMedium)
            case 11: // dusk under clouds, and 4 moons
                card(low(.cloud, rising: false, after: -3), .systemMedium)
                card(low(.snow, rising: true, after: 3), .systemMedium)
                ForEach([[4.0, 50], [90, 130], [180, 300]], id: \.self) { row in
                    HStack(spacing: 8) { ForEach(row, id: \.self) { card(moon($0), .systemSmall, CGSize(width: 170, height: 125)) } }
                }
            case 12: // what is about to fall; the moon of today
                card(soon(.cloud, .snow, day: true), .systemMedium)
                card(soon(.partly, .drizzle, day: false), .systemMedium, CGSize(width: 329, height: 155))
                HStack(spacing: 8) { card(soon(.clear, .drizzle, day: false), .systemSmall); card(soon(.fog, .storm, day: true), .systemSmall) }
                card(quiet(soon(.partly, .snow, day: true)), .systemMedium)
            case 13: // rain
                card(model(.rain, day: true), .systemMedium)
                card(model(.drizzle, day: true), .systemMedium)
                card(model(.storm, day: false), .systemMedium)
                HStack(spacing: 8) { card(model(.rain, day: false), .systemSmall); card(model(.drizzle, day: false), .systemSmall) }
            case 14: // the alarm: by days, once, off
                card(with(model(.cloud, day: true), days: [2, 3, 4, 5, 6], line: .feels, range: true), .systemMedium)
                card(with(model(.partly, day: true), days: [2, 3, 5, 7], line: .sun, range: true), .systemMedium, CGSize(width: 329, height: 155))
                card(with(model(.fog, day: true), line: .hours), .systemMedium)
                HStack(spacing: 8) {
                    card(with(model(.cloud, day: false), days: [2, 3, 5, 7], line: .feels, range: true), .systemSmall)
                    card(with(model(.snow, day: true), alarm: false, line: .feels, range: true), .systemSmall)
                }
            case 15: // the alarm is off; the lights; colours that change from top to bottom
                card(with(model(.snow, day: true), alarm: false, line: .hours, range: true, festive: true, ink: .gold), .systemMedium)
                card(with(model(.partly, day: false), days: [1, 7], festive: true, ink: .ice), .systemMedium)
                card(with(model(.clear, day: false), alarm: false, line: .sun, festive: true, ink: .sunset), .systemMedium)
                HStack(spacing: 8) {
                    card(with(model(.clear, day: true), days: [1, 2, 3, 4, 5, 6, 7], festive: true, ink: .gold), .systemSmall)
                    card(with(model(.cloud, day: false), alarm: false, line: .hours, festive: true, ink: .ice), .systemSmall)
                }
            case 16: // the large one with all of it, and the Lock Screen
                card(with(model(.cloud, day: true), days: [2, 3, 4, 5, 6], line: .feels, range: true, festive: true), .systemLarge)
                HStack(spacing: 24) {
                    LockView(m: soon(.cloud, .snow, day: true), family: .accessoryCircular).frame(width: 72, height: 72)
                    LockView(m: with(soon(.cloud, .snow, day: true), days: [2, 3, 4, 5, 6]), family: .accessoryRectangular).frame(width: 170, height: 72, alignment: .leading)
                }
                LockView(m: soon(.cloud, .snow, day: true), family: .accessoryInline)
            case 17: // thunder: another flash each minute
                card(later(model(.storm, day: true), 1), .systemMedium)
                card(later(model(.storm, day: false), 2), .systemMedium)
                HStack(spacing: 8) { card(later(model(.storm, day: true), 3), .systemSmall); card(later(model(.storm, day: false), 4), .systemSmall) }
            case 18:
                card(later(model(.storm, day: true), 3), .systemLarge)
                card(later(model(.storm, day: false), 5), .systemMedium)
            case 19: // a rainbow, a shooting star, a city of its own, the air
                card(bow(.partly), .systemMedium)
                card(star(0), .systemMedium)
                card(named(with(model(.cloud, day: true), days: [2, 3, 4, 5, 6], line: .air)), .systemMedium)
                HStack(spacing: 8) { card(bow(.clear), .systemSmall); card(named(star(1)), .systemSmall) }
            case 20:
                card(bow(.partly), .systemLarge)
                card(named(with(model(.snow, day: false), alarm: false, line: .air, range: true)), .systemMedium)
            case 21: // the weather on the digits: rime, ice, drops, snow
                ForEach(0..<4, id: \.self) { i in card(coated(i, face: .rounded, day: true), .systemMedium) }
            case 22: // thin digits at night, a colour, a line around them, small ones
                card(coated(0, face: .thin, ink: .yellow), .systemMedium)
                card(coated(1, face: .bold, solid: 0.65, edge: .dark), .systemMedium)
                card(coated(3, face: .thin, ink: .gold, edge: .dark), .systemMedium)
                HStack(spacing: 8) { card(coated(2, face: .thin), .systemSmall); card(coated(3, face: .rounded), .systemSmall) }
            default: card(model(.rain, day: true), .systemLarge)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }
}
#endif
