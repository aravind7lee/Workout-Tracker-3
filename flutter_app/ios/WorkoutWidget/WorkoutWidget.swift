import ActivityKit
import SwiftUI
import WidgetKit

@main
struct GrindXWidgetBundle: WidgetBundle {
    var body: some Widget {
        LiveWorkoutWidget()
        TodayWorkoutWidget()
        StepsWidget()
        WaterWidget()
        CaloriesWidget()
    }
}

struct LiveWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.exercise).font(.headline)
                    if let set = context.state.setNumber {
                        Text(setLabel(set, of: context.state.setCount)).font(.subheadline)
                    }
                }
                Spacer()
                countdown(context.state)
            }
            .padding(16)
            .activityBackgroundTint(Color(white: 0.09))
            .foregroundStyle(.white)
            .widgetURL(URL(string: "grindx://workout/resume"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "dumbbell.fill").foregroundStyle(.red)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 2) {
                        Text(context.state.exercise).lineLimit(1)
                        if let set = context.state.setNumber {
                            Text(setLabel(set, of: context.state.setCount))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } compactLeading: {
                if let set = context.state.setNumber {
                    Text("Set \(set)")
                } else {
                    Image(systemName: "dumbbell.fill")
                }
            } compactTrailing: {
                countdown(context.state)
            } minimal: {
                Image(systemName: "dumbbell.fill")
            }
            .widgetURL(URL(string: "grindx://workout/resume"))
        }
    }

    private func setLabel(_ set: Int, of count: Int?) -> String {
        if let count, count >= set { return "Set \(set) of \(count)" }
        return "Set \(set)"
    }

    @ViewBuilder
    private func countdown(_ state: WorkoutAttributes.ContentState) -> some View {
        let now = Date.now
        if let deadline = state.deadline, deadline > now {
            Text(timerInterval: now...deadline, countsDown: true)
                .monospacedDigit()
                .accessibilityLabel("Rest remaining")
        } else {
            Text(state.paused ? "Paused" : "Ready")
        }
    }
}

struct TodayWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GrindXTodayWorkout", provider: WorkoutTimeline()) { entry in
            if #available(iOS 17.0, *) {
                tile(entry).containerBackground(for: .widget) { Color(white: 0.09) }
            } else {
                tile(entry).padding().background(Color(white: 0.09))
            }
        }
        .configurationDisplayName("Today’s workout")
        .description("See your scheduled routine and start it in GrindX.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }

    private func tile(_ entry: WorkoutEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Today’s workout", systemImage: "dumbbell.fill")
                .font(.caption)
            Text(entry.workout ?? "No workout scheduled")
                .font(.headline)
                .lineLimit(2)
            Spacer(minLength: 0)
            Text("Start workout")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.60, blue: 0.54))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .widgetURL(URL(string: "grindx://workout/start"))
    }
}

struct WorkoutEntry: TimelineEntry {
    let date: Date
    let workout: String?
}

struct WorkoutTimeline: TimelineProvider {
    func placeholder(in context: Context) -> WorkoutEntry {
        WorkoutEntry(date: .now, workout: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (WorkoutEntry) -> Void) {
        completion(entry(at: .now, schedule: schedule()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WorkoutEntry>) -> Void) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let schedule = schedule()
        let entries = (0...7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today).map {
                entry(at: $0, schedule: schedule)
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func schedule() -> [String: String] {
        UserDefaults(suiteName: "group.www.arav.grindx")?
            .dictionary(forKey: "workoutSchedule") as? [String: String] ?? [:]
    }

    private func entry(at date: Date, schedule: [String: String]) -> WorkoutEntry {
        let weekday = (Calendar.current.component(.weekday, from: date) + 5) % 7 + 1
        return WorkoutEntry(date: date, workout: schedule[String(weekday)])
    }
}
