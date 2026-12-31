import SwiftUI
import WidgetKit

private let appGroup = "group.com.molli.momentum"
private let dataKey = "momentum_widget"

/// `homeWidget` es la marca con la que el plugin reconoce el toque.
private let habitsURL = URL(string: "momentum://habits?homeWidget")

struct MomentumEntry: TimelineEntry {
  let date: Date
  let payload: WidgetPayload?
  let day: DaySnapshot?
}

struct MomentumProvider: TimelineProvider {
  private func load() -> WidgetPayload? {
    WidgetPayload.decode(UserDefaults(suiteName: appGroup)?.string(forKey: dataKey))
  }

  private func entries() -> [MomentumEntry] {
    let now = Date()
    guard let payload = load() else {
      return [MomentumEntry(date: now, payload: nil, day: nil)]
    }
    return planDays(payload, now: now, calendar: Calendar(identifier: .gregorian)).map {
      MomentumEntry(date: $0.date, payload: payload, day: $0.day)
    }
  }

  func placeholder(in context: Context) -> MomentumEntry { .sample }

  func getSnapshot(in context: Context, completion: @escaping (MomentumEntry) -> Void) {
    let current = entries()[0]
    // En la galería, sin datos todavía, un ejemplo dice más que un aviso.
    let useSample = context.isPreview && (current.day?.habits.isEmpty ?? true)
    completion(useSample ? .sample : current)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MomentumEntry>) -> Void) {
    // La app pide recargar con cada cambio; los días ya vienen en la lista.
    completion(Timeline(entries: entries(), policy: .never))
  }
}

@main
struct MomentumWidget: Widget {
  private var spanish: Bool { Locale.preferredLanguages.first?.hasPrefix("es") ?? true }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "MomentumWidget", provider: MomentumProvider()) { entry in
      MomentumWidgetView(entry: entry)
        .widgetURL(habitsURL)
        .containerBackground(Palette.ink, for: .widget)
    }
    .configurationDisplayName("Momentum")
    .description(
      spanish ? "Tus hábitos de hoy y tu racha." : "Today's habits and your streak."
    )
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}

extension MomentumEntry {
  /// Ejemplo para la galería.
  static var sample: MomentumEntry {
    func habit(_ id: Int, _ name: String, _ icon: String, _ color: String, _ p: Int, _ g: Int, _ t: String)
      -> HabitSnapshot
    {
      HabitSnapshot(
        id: id, name: name, icon: icon, color: color, progress: p, goal: g, text: t, done: p >= g)
    }
    let labels = ["L", "M", "X", "J", "V", "S", "D"]
    let day = DaySnapshot(
      day: "", streak: 12, done: 2, total: 4, percent: 50, summary: "2 / 4",
      week: labels.enumerated().map { i, l in
        WeekDay(
          label: l, number: i + 1, percent: [100, 75, 100, 50, 0, 0, 0][i], today: i == 3,
          future: i > 3)
      },
      habits: [
        habit(1, "Tomar agua", "drop.fill", "#3D8BFF", 5, 8, "5/8"),
        habit(2, "Correr", "figure.run", "#FF6257", 15, 45, "15m/45m"),
        habit(3, "Meditar", "figure.mind.and.body", "#BE68FF", 1, 1, "1/1"),
        habit(4, "Leer", "book.fill", "#2FD37A", 20, 20, "20/20"),
      ])
    let payload = WidgetPayload(
      version: WidgetPayload.supportedVersion, title: "Momentum", openApp: "", empty: "", days: [day])
    return MomentumEntry(date: Date(), payload: payload, day: day)
  }
}
