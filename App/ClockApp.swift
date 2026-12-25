import SwiftUI
import WidgetKit

@main
struct ClockApp: App {
    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-gallery") { Gallery() } else { HomeView() }
                #else
                HomeView()
                #endif
            }
            .preferredColorScheme(.dark)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var settings = Store.settings
    @Published var weather = Store.weather
    @Published var battery = Battery.now
    @Published var problem: String?
    @Published var locating = false
    private let locator = Locator()
    private var alarmWork: Task<Void, Never>?

    init() {
        #if DEBUG
        // for the screenshots: a well-known city with its real forecast
        if ProcessInfo.processInfo.arguments.contains("-demo") { settings.place = Place(name: "Лондон, Великобритания", latitude: 51.51, longitude: -0.13) }
        #endif
    }

    func refresh() async {
        battery = Battery.now
        // a one-time alarm that has rung is off
        if settings.alarm.on, settings.alarm.next(after: .now) == nil {
            settings.alarm.on = false
            Store.settings = settings
        }
        if let p = settings.place { weather = await WeatherService.current(for: p) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func choose(_ place: Place) async {
        settings.place = place
        Store.settings = settings
        weather = nil
        await refresh()
        if weather == nil { problem = "Погода не загрузилась. Проверьте интернет." }
    }

    func locate() async {
        locating = true
        defer { locating = false }
        do { await choose(try await locator.place()) }
        catch Locator.Problem.denied { problem = "Нет доступа к геопозиции. Впишите город вручную или разрешите доступ в настройках iPhone." }
        catch { problem = "Не удалось определить место. Впишите город вручную." }
    }

    /// Changes come in runs while a wheel turns, so the system alarm is set when they stop.
    func alarmChanged() {
        settings.alarm.once = settings.alarm.days.isEmpty ? AlarmSetting.nextTime(hour: settings.alarm.hour, minute: settings.alarm.minute, after: .now) : nil
        Store.settings = settings
        // one at a time: a change waits until the one before it has set or dropped its alarm
        let before = alarmWork
        before?.cancel()
        alarmWork = Task {
            await before?.value
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            let set = settings.alarm
            if let p = await ClockAlarm.apply(set) {
                problem = p
                if settings.alarm == set { settings.alarm.on = false }
            }
            Store.settings = settings
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
