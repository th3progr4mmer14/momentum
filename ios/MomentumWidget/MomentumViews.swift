import SwiftUI
import WidgetKit

/// Los tonos de lib/core/theme/app_colors.dart. El widget siempre es oscuro.
enum Palette {
  static let ink = Color(hex: "#0D0C14")
  static let raised = Color(hex: "#242133")
  static let track = Color(hex: "#302C43")
  static let text = Color(hex: "#F6F3FF")
  static let muted = Color(hex: "#A8A2C0")
  static let spark = Color(hex: "#FFD23F")
}

extension Color {
  init(hex: String) {
    let v = UInt32(hex.dropFirst(), radix: 16) ?? 0xFFFFFF
    self.init(
      red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255,
      blue: Double(v & 0xFF) / 255)
  }
}

struct MomentumWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: MomentumEntry

  var body: some View {
    Group {
      if let day = entry.day {
        if day.habits.isEmpty {
          MessageView(text: entry.payload?.empty ?? "")
        } else {
          switch family {
          case .systemSmall: SmallView(day: day)
          case .systemMedium: MediumView(day: day)
          default: LargeView(title: entry.payload?.title ?? "", day: day)
          }
        }
      } else {
        MessageView(text: entry.payload?.openApp ?? "Abre Momentum para ver tus hábitos")
      }
    }
    .fontDesign(.rounded)
    .foregroundStyle(Palette.text)
  }
}

struct MessageView: View {
  let text: String

  var body: some View {
    VStack(spacing: 10) {
      Image(systemName: "flame.fill").font(.title2).foregroundStyle(Palette.spark)
      Text(text).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
        .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct Ring: View {
  let percent: Int
  let color: Color
  var track: Color = Palette.track
  let width: CGFloat

  var body: some View {
    ZStack {
      Circle().stroke(track, lineWidth: width)
      if percent > 0 {
        Circle()
          .trim(from: 0, to: CGFloat(percent) / 100)
          .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
          .rotationEffect(.degrees(-90))
          .widgetAccentable()
      }
    }
    .padding(width / 2)
  }
}

struct StreakLabel: View {
  let streak: Int
  let size: CGFloat

  var body: some View {
    HStack(spacing: 4) {
      Text("🔥").font(.system(size: size * 0.9))
        .grayscale(streak == 0 ? 1 : 0).opacity(streak == 0 ? 0.5 : 1)
      Text("\(streak)").font(.system(size: size, weight: .bold)).monospacedDigit()
    }
  }
}

// MARK: - Pequeño

struct SmallView: View {
  let day: DaySnapshot

  var body: some View {
    VStack(spacing: 8) {
      ZStack {
        Ring(percent: day.percent, color: Palette.spark, width: 11)
        Text("\(day.percent)%")
          .font(.system(size: 25, weight: .heavy)).monospacedDigit()
          .minimumScaleFactor(0.6).lineLimit(1).padding(.horizontal, 16)
      }
      StreakLabel(streak: day.streak, size: 18)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

// MARK: - Mediano

struct MediumView: View {
  let day: DaySnapshot

  var body: some View {
    let habits = Array(day.habits.prefix(4))
    // 1 o 2 hábitos van a todo lo ancho; 3 o 4, en cuadrícula.
    let columns = habits.count > 2 ? 2 : 1
    let rows = stride(from: 0, to: habits.count, by: columns).map {
      Array(habits[$0..<min($0 + columns, habits.count)])
    }
    VStack(spacing: 8) {
      ForEach(rows, id: \.first?.id) { row in
        HStack(spacing: 8) { ForEach(row) { HabitTile(habit: $0, stacked: true) } }
      }
    }
  }
}

// MARK: - Grande

struct LargeView: View {
  let title: String
  let day: DaySnapshot

  var body: some View {
    VStack(spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(title).font(.system(size: 24, weight: .heavy))
        Text(day.summary).font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.muted)
          .lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: 4)
        StreakLabel(streak: day.streak, size: 18)
      }
      HStack(spacing: 0) {
        ForEach(Array(day.week.enumerated()), id: \.offset) { _, d in
          WeekDayView(day: d).frame(maxWidth: .infinity)
        }
      }
      // Tantos hábitos como quepan en este iPhone.
      ViewThatFits(in: .vertical) {
        HabitList(habits: day.habits, count: 6)
        HabitList(habits: day.habits, count: 5)
        HabitList(habits: day.habits, count: 4)
        HabitList(habits: day.habits, count: 3)
      }
      .frame(maxHeight: .infinity, alignment: .top)
    }
  }
}

struct HabitList: View {
  let habits: [HabitSnapshot]
  let count: Int

  var body: some View {
    let hidden = habits.count - count
    VStack(spacing: 6) {
      ForEach(habits.prefix(count)) {
        HabitTile(habit: $0, stacked: false).frame(minHeight: 36, maxHeight: 48)
      }
      if hidden > 0 {
        Text("+\(hidden)").font(.system(size: 12, weight: .semibold))
          .foregroundStyle(Palette.muted)
      }
    }
  }
}

struct WeekDayView: View {
  let day: WeekDay

  var body: some View {
    let full = day.percent >= 100
    VStack(spacing: 4) {
      Text(day.label).font(.system(size: 11, weight: .semibold))
        .foregroundStyle(day.today ? Palette.text : Palette.muted)
      ZStack {
        Ring(percent: day.percent, color: Palette.spark, width: 3.5)
        Text("\(day.number)")
          .font(.system(size: 12, weight: full || day.today ? .bold : .medium)).monospacedDigit()
          .foregroundStyle(full ? Palette.spark : day.today ? Palette.text : Palette.muted)
      }
      .frame(width: 32, height: 32)
    }
    .padding(.vertical, 4).padding(.horizontal, 4)
    .background(day.today ? Palette.raised : .clear, in: RoundedRectangle(cornerRadius: 12))
    .opacity(day.future ? 0.5 : 1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(day.label) \(day.number), \(day.percent)%")
  }
}

// MARK: - Hábito

/// Igual que en la app: cada card es su barra de progreso y se enciende
/// completa al cumplir la meta.
struct HabitTile: View {
  @Environment(\.widgetRenderingMode) private var mode
  let habit: HabitSnapshot

  /// Nombre y progreso en dos renglones (mediano) o en uno (grande).
  let stacked: Bool

  var body: some View {
    let color = Color(hex: habit.color)
    // En los modos con tinte el sistema aplana los colores: un relleno sólido
    // taparía el texto.
    let solid = habit.done && mode == .fullColor
    let front = solid ? Palette.ink : Palette.text

    HStack(spacing: 9) {
      Image(systemName: habit.icon)
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(solid ? Palette.ink : color)
        .frame(width: 22)
        .widgetAccentable()
      if stacked {
        VStack(alignment: .leading, spacing: 1) {
          Text(habit.name).font(.system(size: 14, weight: .bold))
          Text(habit.text).font(.system(size: 12, weight: .medium)).opacity(solid ? 0.85 : 0.75)
        }
        .lineLimit(1)
        Spacer(minLength: 0)
      } else {
        Text(habit.name).font(.system(size: 15, weight: .bold)).lineLimit(1)
        Spacer(minLength: 4)
        Text(habit.text).font(.system(size: 12, weight: .medium)).opacity(solid ? 0.85 : 0.75)
          .lineLimit(1).layoutPriority(1)
      }
      if habit.done {
        Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy))
      }
    }
    .foregroundStyle(front)
    .padding(.horizontal, 11)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background {
      GeometryReader { box in
        ZStack(alignment: .leading) {
          color.opacity(solid ? 1 : 0.2)
          if !solid {
            color.opacity(0.3).frame(width: box.size.width * habit.fraction)
          }
        }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(habit.name), \(habit.text)")
  }
}
