import AppIntents
import SwiftUI
import UIKit
import WidgetKit

/// Today's steps, water and calories, written by the app into the shared
/// App Group as the "homeWidgets" dictionary.
private let store = UserDefaults(suiteName: "group.www.arav.grindx")
private let accent = Color(red: 0.90, green: 0.28, blue: 0.18)
// Follows the system light or dark appearance.
private let background = Color(UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(white: 0.09, alpha: 1)
        : UIColor(red: 0.965, green: 0.957, blue: 0.945, alpha: 1)
})

struct StatsEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let stepGoal: Int
    let water: Int
    let waterGoal: Int
    let calories: Int
    let calorieGoal: Int

    static func load(at date: Date = .now) -> StatsEntry {
        let data = store?.dictionary(forKey: "homeWidgets") ?? [:]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // Yesterday's numbers are not shown as today's.
        let current = data["date"] as? String == formatter.string(from: date)
        func value(_ key: String) -> Int { current ? (data[key] as? Int ?? 0) : 0 }
        func goal(_ key: String, _ fallback: Int) -> Int {
            let goal = data[key] as? Int ?? fallback
            return goal > 0 ? goal : fallback
        }
        return StatsEntry(
            date: date,
            steps: value("steps"), stepGoal: goal("stepGoal", 8000),
            water: value("water") + (store?.integer(forKey: "pendingWater") ?? 0),
            waterGoal: goal("waterGoal", 3000),
            calories: value("calories"), calorieGoal: goal("calorieGoal", 2000))
    }
}

struct StatsTimeline: TimelineProvider {
    func placeholder(in context: Context) -> StatsEntry {
        StatsEntry(date: .now, steps: 5200, stepGoal: 8000, water: 1500,
                   waterGoal: 3000, calories: 1400, calorieGoal: 2400)
    }

    func getSnapshot(in context: Context, completion: @escaping (StatsEntry) -> Void) {
        completion(StatsEntry.load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatsEntry>) -> Void) {
        // Refresh at least every 30 minutes, and at midnight for the new day.
        let next = Date.now.addingTimeInterval(30 * 60)
        let midnight = Calendar.current.startOfDay(for: .now).addingTimeInterval(24 * 3600)
        completion(Timeline(entries: [StatsEntry.load()], policy: .after(min(next, midnight))))
    }
}

private func grouped(_ value: Int) -> String {
    NumberFormatter.localizedString(from: NSNumber(value: value), number: .decimal)
}

private func share(_ value: Int, of goal: Int) -> Double {
    goal <= 0 ? 0 : min(1, Double(value) / Double(goal))
}

extension View {
    @ViewBuilder
    func statsBackground() -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(for: .widget) { background }
        } else {
            self.padding().background(background)
        }
    }
}

struct StepsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GrindXSteps", provider: StatsTimeline()) { entry in
            VStack(spacing: 6) {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.15), lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: share(entry.steps, of: entry.stepGoal))
                        .stroke(accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(grouped(entry.steps))
                        .font(.headline.monospacedDigit())
                        .minimumScaleFactor(0.6)
                }
                .frame(width: 84, height: 84)
                Text("of \(grouped(entry.stepGoal)) steps")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Steps \(entry.steps) of \(entry.stepGoal)")
            .widgetURL(URL(string: "grindx://open/steps"))
            .statsBackground()
        }
        .configurationDisplayName("Steps")
        .description("Today's steps against your goal.")
        .supportedFamilies([.systemSmall])
    }
}

/// "+250 ml" on the Water widget. The app adds it to today's water on open.
@available(iOS 17.0, *)
struct AddWaterIntent: AppIntent {
    static var title: LocalizedStringResource = "Log 250 ml of water"

    func perform() async throws -> some IntentResult {
        let pending = store?.integer(forKey: "pendingWater") ?? 0
        store?.set(min(12000, pending + 250), forKey: "pendingWater")
        WidgetCenter.shared.reloadTimelines(ofKind: "GrindXWater")
        return .result()
    }
}

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GrindXWater", provider: StatsTimeline()) { entry in
            VStack(alignment: .leading, spacing: 8) {
                Text("Water").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text("\(grouped(entry.water)) / \(grouped(entry.waterGoal)) ml")
                    .font(.headline.monospacedDigit())
                    .minimumScaleFactor(0.7)
                ProgressView(value: share(entry.water, of: entry.waterGoal)).tint(accent)
                Spacer(minLength: 0)
                if #available(iOS 17.0, *) {
                    Button(intent: AddWaterIntent()) {
                        Label("+250 ml", systemImage: "drop.fill").font(.footnote.weight(.bold))
                    }
                    .tint(accent)
                    .accessibilityLabel("Log 250 millilitres of water")
                } else {
                    Link(destination: URL(string: "grindx://open/water")!) {
                        Label("+250 ml", systemImage: "drop.fill").font(.footnote.weight(.bold))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(.primary)
            .widgetURL(URL(string: "grindx://open/nutrition"))
            .statsBackground()
        }
        .configurationDisplayName("Water")
        .description("Today's water, with a button to log a glass.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CaloriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GrindXCalories", provider: StatsTimeline()) { entry in
            let left = entry.calorieGoal - entry.calories
            VStack(alignment: .leading, spacing: 8) {
                Text("Calories").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text("\(grouped(entry.calories)) / \(grouped(entry.calorieGoal)) kcal")
                    .font(.headline.monospacedDigit())
                    .minimumScaleFactor(0.7)
                ProgressView(value: share(entry.calories, of: entry.calorieGoal)).tint(accent)
                Text(left >= 0 ? "\(grouped(left)) kcal left" : "\(grouped(-left)) kcal over")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(.primary)
            .accessibilityElement(children: .combine)
            .widgetURL(URL(string: "grindx://open/nutrition"))
            .statsBackground()
        }
        .configurationDisplayName("Calories")
        .description("Today's calories against your target.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
