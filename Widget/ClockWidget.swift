import AppIntents
import SwiftUI
import WidgetKit

enum FaceChoice: String, AppEnum {
    case thin, bold, narrow, regular, rounded, serif, mono

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Шрифт часов"
    static let caseDisplayRepresentations: [FaceChoice: DisplayRepresentation] = [
        .thin: "Узкий тонкий",
        .bold: "Узкий жирный",
        .narrow: "Очень узкий",
        .regular: "Обычный",
        .rounded: "Округлый",
        .serif: "С засечками",
        .mono: "Моноширинный",
    ]
}

enum InkChoice: String, AppEnum {
    case white, yellow, orange, coral, pink, lilac, sky, mint, gold, ice, sunset

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Цвет часов"
    static let caseDisplayRepresentations: [InkChoice: DisplayRepresentation] = [
        .white: "Белый",
        .yellow: "Жёлтый",
        .orange: "Оранжевый",
        .coral: "Коралловый",
        .pink: "Розовый",
        .lilac: "Сиреневый",
        .sky: "Голубой",
        .mint: "Мятный",
        .gold: "Золото (переход)",
        .ice: "Лёд (переход)",
        .sunset: "Закат (переход)",
    ]
}

enum ClearChoice: String, AppEnum {
    case none, slight, medium, strong

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Прозрачность часов"
    static let caseDisplayRepresentations: [ClearChoice: DisplayRepresentation] = [
        .none: "Нет",
        .slight: "Лёгкая (20 %)",
        .medium: "Средняя (35 %)",
        .strong: "Сильная (50 %)",
    ]

    var solid: Double {
        switch self {
        case .none: 1
        case .slight: 0.8
        case .medium: 0.65
        case .strong: 0.5
        }
    }
}

enum EdgeChoice: String, AppEnum {
    case none, dark, light, same

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Обводка часов"
    static let caseDisplayRepresentations: [EdgeChoice: DisplayRepresentation] = [
        .none: "Нет",
        .dark: "Тёмная",
        .light: "Белая",
        .same: "В цвет часов",
    ]
}

enum ShadeChoice: String, AppEnum {
    case none, soft, strong

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Тень часов"
    static let caseDisplayRepresentations: [ShadeChoice: DisplayRepresentation] = [
        .none: "Нет",
        .soft: "Мягкая",
        .strong: "Сильная",
    ]
}

enum CoatChoice: String, AppEnum {
    case auto, none, frost, ice, wet, snow

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Погода на цифрах"
    static let caseDisplayRepresentations: [CoatChoice: DisplayRepresentation] = [
        .auto: "По погоде",
        .none: "Нет",
        .frost: "Всегда изморозь",
        .ice: "Всегда лёд",
        .wet: "Всегда капли",
        .snow: "Всегда снег",
    ]
}

enum LineChoice: String, AppEnum {
    case none, feels, hours, sun, air

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Нижняя строка"
    static let caseDisplayRepresentations: [LineChoice: DisplayRepresentation] = [
        .none: "Нет",
        .feels: "Ощущается и ветер",
        .hours: "Погода по часам",
        .sun: "Восход и закат",
        .air: "Воздух и УФ",
    ]
}

/// One of the cities saved in the app.
struct CityChoice: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Город"
    static let defaultQuery = CityQuery()
    /// The full name.
    let id: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

struct CityQuery: EntityQuery {
    func entities(for ids: [String]) async throws -> [CityChoice] { ids.map { CityChoice(id: $0) } }
    func suggestedEntities() async throws -> [CityChoice] { Store.settings.places.map { CityChoice(id: $0.name) } }
}

/// What "Edit Widget" shows.
struct ClockOptions: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Часы и погода"

    /// Empty: the main city of the app.
    @Parameter(title: "Город") var city: CityChoice?
    @Parameter(title: "Шрифт часов", default: .thin) var face: FaceChoice
    @Parameter(title: "Цвет часов", default: .white) var ink: InkChoice
    @Parameter(title: "Прозрачность часов", default: ClearChoice.none) var clear: ClearChoice
    @Parameter(title: "Обводка часов", default: EdgeChoice.none) var edge: EdgeChoice
    @Parameter(title: "Тень часов", default: ShadeChoice.none) var shade: ShadeChoice
    @Parameter(title: "Погода на цифрах", default: CoatChoice.auto) var coat: CoatChoice
    @Parameter(title: "Максимум и минимум", default: false) var range: Bool
    @Parameter(title: "Нижняя строка", default: LineChoice.none) var line: LineChoice
    @Parameter(title: "Будильник", default: true) var alarm: Bool
    @Parameter(title: "Праздничный вид", default: true) var festive: Bool
}

struct ClockEntry: TimelineEntry {
    let date: Date
    let model: ClockModel
}

struct ClockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: .now, model: ClockModel(date: .now, hasPlace: true))
    }

    func snapshot(for options: ClockOptions, in context: Context) async -> ClockEntry {
        await entries(options, count: 1, maxAge: .infinity)[0]
    }

    /// One picture a minute for 90 minutes. iOS is asked for new ones every 30 minutes, for the weather;
    /// the rest is a reserve for when it comes late.
    func timeline(for options: ClockOptions, in context: Context) async -> Timeline<ClockEntry> {
        Timeline(entries: await entries(options, count: 90, maxAge: 25 * 60), policy: .after(.now.addingTimeInterval(30 * 60)))
    }

    private func entries(_ options: ClockOptions, count: Int, maxAge: TimeInterval) async -> [ClockEntry] {
        let s = Store.settings, now = Date()
        var weather: Weather?
        // a city that has been removed from the app gives way to the main one
        let own = options.city.flatMap { c in s.places.first { $0.name == c.id } }, place = own ?? s.place
        if let place { weather = await WeatherService.current(for: place, maxAge: maxAge) }
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        return (0..<count).map { i in
            let date = i == 0 ? now : minute.addingTimeInterval(Double(i) * 60)
            return ClockEntry(date: date, model: ClockModel(date: date, weather: weather, alarm: s.alarm.next(after: date), alarmDays: s.alarm.dayNames, hasPlace: place != nil,
                                                            face: Face(rawValue: options.face.rawValue) ?? .thin, ink: Ink(rawValue: options.ink.rawValue) ?? .white, solid: options.clear.solid,
                                                            edge: Edge(rawValue: options.edge.rawValue) ?? .none, shade: Shade(rawValue: options.shade.rawValue) ?? .none, coat: Coat(rawValue: options.coat.rawValue) ?? .auto, showsAlarm: options.alarm,
                                                            showsRange: options.range, line: Line(rawValue: options.line.rawValue) ?? .none, festive: options.festive, city: own?.short))
        }
    }
}

struct ClockEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClockEntry

    var body: some View {
        switch family {
        case .accessoryRectangular, .accessoryCircular, .accessoryInline:
            LockView(m: entry.model, family: family).containerBackground(.clear, for: .widget)
        default:
            ClockWidgetView(m: entry.model, family: family)
                .containerBackground(for: .widget) { Ground(m: entry.model) }
        }
    }
}

@main
struct ClockWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ClockWeather", intent: ClockOptions.self, provider: ClockProvider()) { ClockEntryView(entry: $0) }
            .configurationDisplayName("Часы и погода")
            .description("Крупные часы, живая погода и будильник.")
            .supportedFamilies([.systemMedium, .systemSmall, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
            .contentMarginsDisabled()
    }
}
