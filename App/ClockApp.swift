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
        .backgroundTask(.appRefresh(Alerts.task)) { await Alerts.inBackground() }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var settings = Store.settings
    @Published var weather = Store.settings.place.flatMap { Store.weather(for: $0) }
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
        // a one-time alarm that has rung is off
        if settings.alarm.on, settings.alarm.next(after: .now) == nil {
            settings.alarm.on = false
            Store.settings = settings
        }
        if let p = settings.place { weather = await WeatherService.current(for: p) }
        await Alerts.plan(settings, weather)
        if settings.rainNotes || settings.frostNotes { Alerts.askForBackground() }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func choose(_ place: Place) async {
        settings.choose(place)
        Store.settings = settings
        weather = Store.weather(for: place)
        await refresh()
        if weather == nil { problem = "Погода не загрузилась. Проверьте интернет." }
    }

    func remove(_ place: Place) async {
        settings.remove(place)
        Store.settings = settings
        Store.forget(place)
        weather = settings.place.flatMap { Store.weather(for: $0) }
        await refresh()
    }

    /// Turning a notification on asks iOS for leave first.
    func notesChanged(on: Bool) async {
        if on, !(await Alerts.allowed()) {
            settings.rain = false
            settings.frost = false
            problem = "Уведомления запрещены. Разрешите их: Настройки → Приложения → Часы-погода → Уведомления."
        }
        Store.settings = settings
        await Alerts.plan(settings, weather)
        if settings.rainNotes || settings.frostNotes { Alerts.askForBackground() }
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
