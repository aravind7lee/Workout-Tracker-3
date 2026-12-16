import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct WorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let exercise: String
        let setNumber: Int?
        var setCount: Int? = nil
        let paused: Bool
        let deadline: Date?
    }

    let sessionID: String
}
