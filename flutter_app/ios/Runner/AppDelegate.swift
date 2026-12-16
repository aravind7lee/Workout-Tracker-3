import ActivityKit
import CryptoKit
import Security
import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    if let messagingPluginClass = NSClassFromString("FLTFirebaseMessagingPlugin") as? NSObject.Type {
      let selector = NSSelectorFromString("configureNotificationCenterDelegate")
      if messagingPluginClass.responds(to: selector) {
        messagingPluginClass.perform(selector)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "GrindXDeviceClock"
    ) as FlutterPluginRegistrar? else { return }
    let workout = FlutterMethodChannel(
      name: "grindx/workout", binaryMessenger: registrar.messenger()
    )
    workout.setMethodCallHandler { call, result in
      if ["protectCapsuleAudio", "readCapsuleAudio", "clearCapsuleKey"].contains(call.method) {
        do {
          if call.method == "clearCapsuleKey" {
            try CapsuleAudioKey.clear()
            result(nil)
          } else if let bytes = call.arguments as? FlutterStandardTypedData {
            let key = try CapsuleAudioKey.load(create: call.method == "protectCapsuleAudio")
            let output: Data?
            if call.method == "protectCapsuleAudio" {
              output = try AES.GCM.seal(bytes.data, using: key).combined
            } else {
              let box = try AES.GCM.SealedBox(combined: bytes.data)
              output = try AES.GCM.open(box, using: key)
            }
            result(output.map { FlutterStandardTypedData(bytes: $0) })
          } else {
            result(FlutterError(code: "capsule_audio", message: "Missing audio data", details: nil))
          }
        } catch {
          result(FlutterError(code: "capsule_audio", message: "Voice note unavailable", details: nil))
        }
        return
      }
      if call.method == "takeWorkoutLaunch" {
        result(SceneDelegate.takeWorkoutLaunch())
        return
      }
      if call.method == "workoutWidget" {
        UserDefaults(suiteName: "group.www.arav.grindx")?.set(
          call.arguments as? [String: String] ?? [:], forKey: "workoutSchedule"
        )
        WidgetCenter.shared.reloadTimelines(ofKind: "GrindXTodayWorkout")
        result(nil)
        return
      }
      guard call.method == "liveWorkout" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard #available(iOS 16.2, *) else {
        result(nil)
        return
      }
      let payload = call.arguments as? [String: Any]
      let id = payload?["id"] as? String
      let state = WorkoutAttributes.ContentState(
        exercise: payload?["exercise"] as? String ?? "Workout in progress",
        setNumber: payload?["set"] as? Int,
        setCount: payload?["total"] as? Int,
        paused: payload?["paused"] as? Bool ?? false,
        deadline: (payload?["deadline"] as? NSNumber).map {
          Date(timeIntervalSince1970: $0.doubleValue / 1000)
        }
      )
      Task { @MainActor in
        do {
          try await Self.publishWorkout(id: id, state: state)
          result(nil)
        } catch {
          result(FlutterError(
            code: "live_activity", message: error.localizedDescription, details: nil
          ))
        }
      }
    }
    let gymLocation = FlutterMethodChannel(
      name: "grindx/gym_location", binaryMessenger: registrar.messenger()
    )
    gymLocation.setMethodCallHandler { call, result in
      guard let arguments = call.arguments as? [String: String],
            let key = arguments["key"],
            key.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
        result(FlutterError(code: "gym_location", message: "Invalid storage key", details: nil))
        return
      }
      do {
        let files = FileManager.default
        var directory = try files.url(
          for: .applicationSupportDirectory, in: .userDomainMask,
          appropriateFor: nil, create: true
        ).appendingPathComponent("GymLocation", isDirectory: true)
        let url = directory.appendingPathComponent(key, isDirectory: false)
        switch call.method {
        case "read":
          result(files.fileExists(atPath: url.path)
            ? try String(contentsOf: url, encoding: .utf8) : nil)
        case "write":
          guard let location = arguments["location"], location.utf8.count <= 128 else {
            result(FlutterError(code: "gym_location", message: "Invalid location", details: nil))
            return
          }
          try files.createDirectory(at: directory, withIntermediateDirectories: true)
          var resources = URLResourceValues()
          resources.isExcludedFromBackup = true
          try directory.setResourceValues(resources)
          try Data(location.utf8).write(to: url, options: [.atomic, .completeFileProtection])
          result(nil)
        case "remove":
          if files.fileExists(atPath: url.path) {
            try files.removeItem(at: url)
          }
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch {
        result(FlutterError(
          code: "gym_location", message: "Gym location storage is unavailable", details: nil
        ))
      }
    }
    let channel = FlutterMethodChannel(
      name: "grindx/device_clock", binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "timeZone" {
        result(TimeZone.current.identifier)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  @available(iOS 16.2, *)
  @MainActor
  private static func publishWorkout(
    id: String?, state: WorkoutAttributes.ContentState
  ) async throws {
    var match: Activity<WorkoutAttributes>?
    for activity in Activity<WorkoutAttributes>.activities {
      if activity.attributes.sessionID == id && match == nil {
        match = activity
      } else {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
    }
    guard let id else { return }
    let content = ActivityContent(state: state, staleDate: state.deadline)
    if let match {
      await match.update(content)
    } else if ActivityAuthorizationInfo().areActivitiesEnabled {
      _ = try Activity.request(
        attributes: WorkoutAttributes(sessionID: id),
        content: content,
        pushType: nil
      )
    }
  }
}

private enum CapsuleAudioKey {
  private static let item: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "www.arav.grindx.capsules",
    kSecAttrAccount as String: "device-audio-key",
  ]

  private enum Failure: Error { case keychain(OSStatus) }

  static func load(create: Bool) throws -> SymmetricKey {
    var query = item
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var found: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &found)
    if status == errSecSuccess, let data = found as? Data {
      return SymmetricKey(data: data)
    }
    guard create, status == errSecItemNotFound else { throw Failure.keychain(status) }
    let key = SymmetricKey(size: .bits256)
    var attributes = item
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    attributes[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
    let created = SecItemAdd(attributes as CFDictionary, nil)
    if created == errSecDuplicateItem { return try load(create: false) }
    guard created == errSecSuccess else { throw Failure.keychain(created) }
    return key
  }

  static func clear() throws {
    let status = SecItemDelete(item as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw Failure.keychain(status)
    }
  }
}
