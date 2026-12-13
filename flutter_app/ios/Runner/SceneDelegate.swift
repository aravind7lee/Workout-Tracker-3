import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
    private static var workoutLaunch: String?

    static func takeWorkoutLaunch() -> String? {
        let value = workoutLaunch
        workoutLaunch = nil
        return value
    }

    private func handle(_ url: URL) -> Bool {
        guard url.scheme == "grindx", url.host == "workout" else { return false }
        switch url.path {
        case "/start": Self.workoutLaunch = "start"
        case "/resume": Self.workoutLaunch = "resume"
        default: return false
        }
        return true
    }

    private func handle(_ shortcut: UIApplicationShortcutItem) -> Bool {
        guard shortcut.type == "www.arav.grindx.start-workout" else { return false }
        Self.workoutLaunch = "start"
        return true
    }

    override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                        options connectionOptions: UIScene.ConnectionOptions) {
        for context in connectionOptions.urlContexts {
            _ = handle(context.url)
        }
        if let shortcut = connectionOptions.shortcutItem {
            _ = handle(shortcut)
        }
        super.scene(scene, willConnectTo: session, options: connectionOptions)
    }

    override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        let unhandled = Set(URLContexts.filter { !handle($0.url) })
        if !unhandled.isEmpty {
            super.scene(scene, openURLContexts: unhandled)
        }
    }

    override func windowScene(_ windowScene: UIWindowScene,
                              performActionFor shortcutItem: UIApplicationShortcutItem,
                              completionHandler: @escaping (Bool) -> Void) {
        if handle(shortcutItem) {
            completionHandler(true)
        } else {
            super.windowScene(windowScene, performActionFor: shortcutItem,
                              completionHandler: completionHandler)
        }
    }
}
