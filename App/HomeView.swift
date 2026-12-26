import SwiftUI
import WidgetKit

struct HomeView: View {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var phase
    @State private var query = ""
    @State private var found: [Place] = []
    @State private var searched = false

    private static let week: [(Int, String)] = [(2, "Пн"), (3, "Вт"), (4, "Ср"), (5, "Чт"), (6, "Пт"), (7, "Сб"), (1, "Вс")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TimelineView(.everyMinute) { t in
                        let m = ClockModel(date: t.date, weather: app.weather, alarm: app.settings.alarm.next(after: t.date), alarmDays: app.settings.alarm.dayNames, hasPlace: app.settings.place != nil)
                        ClockWidgetView(m: m, family: .systemMedium)
                            .frame(height: 158)
                            .background(Ground(m: m))
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if app.settings.place != nil {
                    Section("Погода на неделю") {
                        if let w = app.weather {
                            TimelineView(.everyMinute) { t in WeekStrip(weather: w, now: t.date) }
                                .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                        } else {
                            Text("Прогноз появится, когда будет интернет").foregroundStyle(.secondary)
                        }
                    }
                }
                place
                notes
                alarm
                Section("Как поставить виджет") {
                    Text("Удерживайте пустое место на экране «Домой», затем «Изменить» → «Добавить виджет» → «Часы-погода». Есть и виджеты для экрана блокировки: круглый, прямоугольный и строка над часами.")
                    Text("Шрифт, цвет, прозрачность, обводка и тень часов, погода на цифрах (изморозь, лёд, капли, снег): удерживайте виджет, затем «Изменить виджет». Там же максимум и минимум за день, нижняя строка (ветер, погода по часам, восход и закат, воздух и УФ), праздничный вид и будильник.")
                    Text("Включённый будильник виден в виджете сам, выключенный не показывается.")
                }
                Section {
                    Link("Погода: Open-Meteo", destination: URL(string: "https://open-meteo.com/")!)
                } footer: {
                    Text("В Open-Meteo уходят только координаты места, округлённые примерно до 1 км, и название города, который вы ищете.")
                }
            }
            .navigationTitle("Часы-погода")
        }
        .task(id: phase) { if phase == .active { await app.refresh() } }
        .alert("Не получилось", isPresented: Binding(get: { app.problem != nil }, set: { if !$0 { app.problem = nil } })) {
            Button("Понятно") {}
        } message: { Text(app.problem ?? "") }
    }

    private var place: some View {
        Section {
            if app.settings.places.isEmpty { LabeledContent("Сейчас", value: "не выбран") }
            ForEach(app.settings.places, id: \.name) { p in
                let main = p.name == app.settings.place?.name
                Button { Task { await app.choose(p) } } label: {
                    HStack {
                        Text(p.name).foregroundStyle(Color.primary)
                        Spacer()
                        if main { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.sun) }
                    }
                }
                .accessibilityAddTraits(main ? .isSelected : [])
                .swipeActions { Button("Удалить", role: .destructive) { Task { await app.remove(p) } } }
            }
            Button { Task { await app.locate() } } label: { Label(app.locating ? "Определяю…" : "Определить моё место", systemImage: "location.fill") }
                .disabled(app.locating)
            TextField("Найти город", text: $query)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { Task { await search() } }
            if searched, found.isEmpty { Text("Ничего не нашлось").foregroundStyle(.secondary) }
            ForEach(Array(found.enumerated()), id: \.offset) { _, p in
                Button(p.name) {
                    found = []
                    query = ""
                    searched = false
                    Task { await app.choose(p) }
                }
            }
        } header: {
            Text("Города")
        } footer: {
            Text("Галочка отмечает главный город. Другой город для виджета: удерживайте виджет, «Изменить виджет», «Город». Удалить город: смахните его влево.")
        }
    }

    private var notes: some View {
        Section {
            Toggle("За час до дождя или снега", isOn: Binding(get: { app.settings.rainNotes }, set: { on in app.settings.rain = on; Task { await app.notesChanged(on: on) } }))
            Toggle("О морозной ночи", isOn: Binding(get: { app.settings.frostNotes }, set: { on in app.settings.frost = on; Task { await app.notesChanged(on: on) } }))
            if app.settings.frostNotes {
                Picker("Мороз от", selection: Binding(get: { app.settings.frostFrom }, set: { v in app.settings.frostLimit = v; Task { await app.notesChanged(on: true) } })) {
                    ForEach([0, -5, -10, -15, -20, -25, -30], id: \.self) { Text(degrees(Double($0)) + "C").tag($0) }
                }
            }
        } header: {
            Text("Уведомления")
        } footer: {
            Text("Для главного города. О морозах — в 20:00, об осадках — с 7 до 22 часов. Прогноз обновляется, когда вы открываете приложение, и изредка в фоне, поэтому открывайте его хотя бы раз в день-два.")
        }
    }

    private var alarm: some View {
        Section {
            Toggle("Будильник", isOn: Binding(get: { app.settings.alarm.on }, set: { app.settings.alarm.on = $0; app.alarmChanged() }))
            DatePicker("Время", selection: Binding(
                get: { Calendar.current.date(bySettingHour: app.settings.alarm.hour, minute: app.settings.alarm.minute, second: 0, of: .now) ?? .now },
                set: {
                    let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                    app.settings.alarm.hour = c.hour ?? 7
                    app.settings.alarm.minute = c.minute ?? 0
                    app.alarmChanged()
                }), displayedComponents: .hourAndMinute)
            HStack(spacing: 6) {
                ForEach(Self.week, id: \.0) { day, name in
                    let on = app.settings.alarm.days.contains(day)
                    Button(name) {
                        if on { app.settings.alarm.days.remove(day) } else { app.settings.alarm.days.insert(day) }
                        app.alarmChanged()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .foregroundStyle(on ? Color.black : .primary)
                    .background(Capsule().fill(on ? Color.sun : Color.gray.opacity(0.25)))
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        } footer: {
            Text(app.settings.alarm.days.isEmpty ? "Прозвенит один раз. Чтобы повторять, выберите дни." : "Повторяется по выбранным дням.")
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count > 1 else { return }
        do {
            found = try await WeatherService.cities(named: text)
            searched = true
        } catch { app.problem = "Поиск не сработал. Проверьте интернет." }
    }
}
