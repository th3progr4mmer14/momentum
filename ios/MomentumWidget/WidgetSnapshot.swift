import Foundation

/// JSON que escribe la app en el App Group
/// (lib/features/home_widget/presentation/widget_payload.dart).
struct WidgetPayload: Decodable {
  static let supportedVersion = 1

  let version: Int
  let title: String
  let openApp: String
  let empty: String
  let days: [DaySnapshot]

  static func decode(_ json: String?) -> WidgetPayload? {
    guard let data = json?.data(using: .utf8),
      let payload = try? JSONDecoder().decode(WidgetPayload.self, from: data),
      payload.version == supportedVersion
    else { return nil }
    return payload
  }
}

struct DaySnapshot: Decodable {
  let day: String
  let streak: Int
  let done: Int
  let total: Int
  let percent: Int
  let summary: String
  let week: [WeekDay]
  let habits: [HabitSnapshot]

  /// Medianoche local de ese día.
  func start(_ calendar: Calendar) -> Date? {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(
      from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }
}

struct WeekDay: Decodable {
  let label: String
  let number: Int
  let percent: Int
  let today: Bool
  let future: Bool
}

struct HabitSnapshot: Decodable, Identifiable {
  let id: Int
  let name: String
  let icon: String
  let color: String
  let progress: Int
  let goal: Int
  let text: String
  let done: Bool

  var fraction: Double { goal <= 0 ? 0 : min(1, max(0, Double(progress) / Double(goal))) }
}

/// Qué mostrar y desde cuándo. `day` es nil si ya no hay datos para esa fecha.
struct PlannedDay {
  let date: Date
  let day: DaySnapshot?
}

/// Hoy desde ahora, y cada día siguiente desde su medianoche. Después del
/// último queda un aviso de abrir la app.
func planDays(_ payload: WidgetPayload, now: Date, calendar: Calendar) -> [PlannedDay] {
  let today = calendar.startOfDay(for: now)
  var plan: [PlannedDay] = []
  var last: Date?
  for day in payload.days {
    guard let start = day.start(calendar) else { continue }
    last = start
    if start < today { continue }
    plan.append(PlannedDay(date: start == today ? now : start, day: day))
  }
  if plan.first.map({ $0.date > now }) ?? true {
    plan.insert(PlannedDay(date: now, day: nil), at: 0)
  }
  if let last, last >= today, let end = calendar.date(byAdding: .day, value: 1, to: last) {
    plan.append(PlannedDay(date: end, day: nil))
  }
  return plan
}
