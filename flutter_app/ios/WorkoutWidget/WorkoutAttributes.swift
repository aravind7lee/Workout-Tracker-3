import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct WorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let exercise: String
        let setNumber: Int?
        let paused: Bool
        let deadline: Date?
    }

    let sessionID: String
}
