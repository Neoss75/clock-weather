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
    case white, yellow, orange, coral, pink, lilac, sky, mint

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

/// What "Edit Widget" shows.
struct ClockOptions: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Часы и погода"

    @Parameter(title: "Шрифт часов", default: .thin) var face: FaceChoice
    @Parameter(title: "Цвет часов", default: .white) var ink: InkChoice
    @Parameter(title: "Прозрачность часов", default: ClearChoice.none) var clear: ClearChoice
    @Parameter(title: "Обводка часов", default: EdgeChoice.none) var edge: EdgeChoice
    @Parameter(title: "Тень часов", default: ShadeChoice.none) var shade: ShadeChoice
    @Parameter(title: "Заряд батареи", default: true) var battery: Bool
    @Parameter(title: "Будильник", default: true) var alarm: Bool
}

struct ClockEntry: TimelineEntry {
    let date: Date
    let model: ClockModel
}

struct ClockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: .now, model: ClockModel(date: .now, battery: Battery(level: 0.8, charging: false), hasPlace: true))
    }

    func snapshot(for options: ClockOptions, in context: Context) async -> ClockEntry {
        await entries(options, count: 1, maxAge: .infinity)[0]
    }

    /// One picture a minute for 90 minutes. iOS is asked for new ones every 30 minutes, for the weather and the battery;
    /// the rest is a reserve for when it comes late.
    func timeline(for options: ClockOptions, in context: Context) async -> Timeline<ClockEntry> {
        Timeline(entries: await entries(options, count: 90, maxAge: 25 * 60), policy: .after(.now.addingTimeInterval(30 * 60)))
    }

    private func entries(_ options: ClockOptions, count: Int, maxAge: TimeInterval) async -> [ClockEntry] {
        let s = Store.settings, now = Date()
        var weather: Weather?
        if let place = s.place { weather = await WeatherService.current(for: place, maxAge: maxAge) }
        let battery = await Battery.now
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        return (0..<count).map { i in
            let date = i == 0 ? now : minute.addingTimeInterval(Double(i) * 60)
            return ClockEntry(date: date, model: ClockModel(date: date, weather: weather, battery: battery, alarm: s.alarm.next(after: date), hasPlace: s.place != nil,
                                                            face: Face(rawValue: options.face.rawValue) ?? .thin, ink: Ink(rawValue: options.ink.rawValue) ?? .white, solid: options.clear.solid,
                                                            edge: Edge(rawValue: options.edge.rawValue) ?? .none, shade: Shade(rawValue: options.shade.rawValue) ?? .none, showsBattery: options.battery, showsAlarm: options.alarm))
        }
    }
}

struct ClockEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClockEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.model.hour.map { degrees($0.temp) + " " + entry.model.sky.word } ?? "Погода").font(.system(size: 15, weight: .semibold))
                StatusLine(m: entry.model)
            }
            .containerBackground(.clear, for: .widget)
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
            .description("Крупные часы, живая погода, заряд и будильник.")
            .supportedFamilies([.systemMedium, .systemSmall, .systemLarge, .accessoryRectangular])
            .contentMarginsDisabled()
    }
}
