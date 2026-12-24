import AlarmKit
import Foundation
import SwiftUI

struct ClockAlarmData: AlarmMetadata {}

/// A real system alarm: it rings in silent mode and in Focus, also when the app is closed.
@MainActor
enum ClockAlarm {
    /// Brings the system alarm in line with the setting. Returns a problem to show, or nil.
    static func apply(_ a: AlarmSetting) async -> String? {
        // this app has 1 alarm: whatever is there is the old one
        for old in (try? AlarmManager.shared.alarms) ?? [] { try? AlarmManager.shared.cancel(id: old.id) }
        guard a.on else { return nil }
        if AlarmManager.shared.authorizationState == .notDetermined { _ = try? await AlarmManager.shared.requestAuthorization() }
        guard AlarmManager.shared.authorizationState == .authorized else {
            return "Разрешите будильники: Настройки iPhone → Приложения → Часы-погода."
        }
        let alert = AlarmPresentation.Alert(
            title: "Будильник",
            stopButton: AlarmButton(text: "Стоп", textColor: .white, systemImageName: "stop.fill"))
        let attributes = AlarmAttributes<ClockAlarmData>(presentation: AlarmPresentation(alert: alert), metadata: ClockAlarmData(), tintColor: .orange)
        let days = a.days.sorted().compactMap(weekday)
        let time = Alarm.Schedule.Relative.Time(hour: a.hour, minute: a.minute)
        let config = AlarmManager.AlarmConfiguration<ClockAlarmData>(
            countdownDuration: nil,
            schedule: .relative(.init(time: time, repeats: days.isEmpty ? .never : .weekly(days))),
            attributes: attributes, stopIntent: nil, secondaryIntent: nil, sound: .default)
        do {
            _ = try await AlarmManager.shared.schedule(id: UUID(), configuration: config)
            return nil
        } catch {
            return "Не удалось поставить будильник: " + error.localizedDescription
        }
    }

    private static func weekday(_ d: Int) -> Locale.Weekday? {
        [1: .sunday, 2: .monday, 3: .tuesday, 4: .wednesday, 5: .thursday, 6: .friday, 7: .saturday][d]
    }
}
