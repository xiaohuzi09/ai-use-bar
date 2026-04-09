import Foundation
import UserNotifications

public final class NotificationService: @unchecked Sendable {
    public static let shared = NotificationService()
    private init() {}

    // `swift run` 启动时不是 .app bundle，直接访问 UNUserNotificationCenter 可能触发 NSException。
    // 仅在打包为 .app 且有 bundle id 时启用系统通知。
    private var isSupportedRuntime: Bool {
        Bundle.main.bundlePath.hasSuffix(".app") && Bundle.main.bundleIdentifier != nil
    }

    public func requestPermissionIfNeeded() {
        guard isSupportedRuntime else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    public func notify(title: String, body: String) {
        guard isSupportedRuntime else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}
