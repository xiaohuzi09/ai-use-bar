import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    private init() {}

    func show() {
        if let window {
            bringToFront(window)
            return
        }

        let contentView = SettingsView()
        let hosting = NSHostingController(rootView: contentView)

        let newWindow = NSWindow(contentViewController: hosting)
        newWindow.title = "设置"
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        newWindow.setContentSize(NSSize(width: 760, height: 520))
        newWindow.minSize = NSSize(width: 680, height: 460)
        newWindow.center()
        newWindow.isReleasedWhenClosed = false
        bringToFront(newWindow)

        self.window = newWindow
    }

    private func bringToFront(_ window: NSWindow) {
        // 菜单栏应用在激活顺序不稳定时，先激活应用再前置窗口更可靠。
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // 兜底：仅在打开时确保窗口到最前，不改变窗口常驻层级。
        window.orderFrontRegardless()
    }
}
