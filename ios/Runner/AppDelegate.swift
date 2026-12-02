import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Scenes create the storyboard's engine after didFinishLaunching. Register
  // plugins and our timer notification channel against that engine, without
  // depending on AppDelegate.window (which is nil under the scene lifecycle).
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerGameNotifications(messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func registerGameNotifications(messenger: FlutterBinaryMessenger) {
      let channel = FlutterMethodChannel(
        name: "com.enzily.app/game_notifications",
        binaryMessenger: messenger
      )
      channel.setMethodCallHandler { call, result in
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "delivered":
          UNUserNotificationCenter.current().getDeliveredNotifications { notifications in
            let cutoff = Date().addingTimeInterval(-86400)
            let expired = notifications.filter { $0.date < cutoff }.map { $0.request.identifier }
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: expired)
            let entries: [[String: Any]] = notifications.filter { $0.date >= cutoff }.map { notification in
              let content = notification.request.content
              let custom = content.userInfo["custom"] as? [String: Any] ?? [:]
              return ["id": custom["i"] as? String ?? notification.request.identifier,
                      "title": content.title, "body": content.body,
                      "createdAt": ISO8601DateFormatter().string(from: notification.date),
                      "data": custom["a"] as? [String: Any] ?? [:]]
            }
            DispatchQueue.main.async { result(entries) }
          }
        case "requestPermission":
          self.requestNotificationPermission(result)
        case "show":
          self.showNotification(args: args, result: result)
        case "schedule":
          self.scheduleNotification(args: args, result: result)
        case "cancel":
          self.cancelNotification(args: args, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private func requestNotificationPermission(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
      result(true)
    }
  }

  private func showNotification(args: [String: Any], result: @escaping FlutterResult) {
    requestNotificationPermission { _ in
      let content = self.notificationContent(args: args)
      let id = self.notificationId(args: args, fallback: "inzeli-game-now")
      let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
      UNUserNotificationCenter.current().add(request) { _ in result(true) }
    }
  }

  private func scheduleNotification(args: [String: Any], result: @escaping FlutterResult) {
    requestNotificationPermission { _ in
      let content = self.notificationContent(args: args)
      let id = self.notificationId(args: args, fallback: "inzeli-game-end")
      let seconds = max(1, self.number(args["delaySeconds"])?.doubleValue ?? 1)
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
      let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
      UNUserNotificationCenter.current().add(request) { _ in result(true) }
    }
  }

  private func cancelNotification(args: [String: Any], result: @escaping FlutterResult) {
    let id = notificationId(args: args, fallback: "inzeli-game-end")
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id])
    result(true)
  }

  private func notificationContent(args: [String: Any]) -> UNMutableNotificationContent {
    let content = UNMutableNotificationContent()
    content.title = args["title"] as? String ?? "إنزلي"
    content.body = args["body"] as? String ?? ""
    content.sound = .default
    content.categoryIdentifier = "INZELI_GAME_TIMER"
    return content
  }

  private func notificationId(args: [String: Any], fallback: String) -> String {
    if let id = number(args["id"]) {
      return "inzeli-\(id.intValue)"
    }
    return fallback
  }

  private func number(_ value: Any?) -> NSNumber? {
    if let number = value as? NSNumber { return number }
    if let int = value as? Int { return NSNumber(value: int) }
    if let double = value as? Double { return NSNumber(value: double) }
    if let string = value as? String, let double = Double(string) {
      return NSNumber(value: double)
    }
    return nil
  }
}
