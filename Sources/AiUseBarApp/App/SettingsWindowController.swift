import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?
    private var isAccessory = true

    private init() {}

    func show() {
        if let window {
            activateAndShow(window)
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

        self.window = newWindow
        activateAndShow(newWindow)
    }

    private func activateAndShow(_ window: NSWindow) {
        isAccessory = NSApp.activationPolicy() == .accessory
        if isAccessory {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
