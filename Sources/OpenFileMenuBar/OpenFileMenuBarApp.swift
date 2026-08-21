import AppKit
import Carbon.HIToolbox
import OpenFileApp
import SwiftUI

@main
struct OpenFileMenuBarApp: App {
    @NSApplicationDelegateAdaptor(OpenFileApplicationDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class OpenFileApplicationDelegate: NSObject, NSApplicationDelegate {
    private let launcherSize = NSSize(width: 1_160, height: 700)
    private var panel: LauncherPanel?
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var globalKeyMonitor: Any?
    private var lastToggleTime = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installGlobalShortcut()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
        if let globalKeyMonitor {
            NSEvent.removeMonitor(globalKeyMonitor)
        }
    }

    func toggleLauncher() {
        guard Date().timeIntervalSince(lastToggleTime) > 0.25 else { return }
        lastToggleTime = Date()
        if panel?.isVisible == true {
            panel?.orderOut(nil)
        } else {
            showLauncher()
        }
    }

    private func showLauncher() {
        let panel = panel ?? makePanel()
        self.panel = panel
        center(panel)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makePanel() -> LauncherPanel {
        let panel = LauncherPanel(
            contentRect: NSRect(origin: .zero, size: launcherSize),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.contentView = NSHostingView(
            rootView: OpenFileRootView(preferredWidth: launcherSize.width, onDismiss: { [weak panel] in
                panel?.orderOut(nil)
            })
        )
        return panel
    }

    private func center(_ panel: NSPanel) {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.visibleFrame.contains(mouseLocation) }) ?? NSScreen.main
        guard let frame = screen?.visibleFrame else {
            panel.center()
            return
        }
        panel.setFrameOrigin(NSPoint(
            x: frame.midX - launcherSize.width / 2,
            y: frame.midY - launcherSize.height / 2
        ))
    }

    private func installGlobalShortcut() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let delegate = Unmanaged<OpenFileApplicationDelegate>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    delegate.toggleLauncher()
                }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        guard handlerStatus == noErr else { return }
        let identifier = EventHotKeyID(signature: 0x4F_46_49_4C, id: 1) // OFIL
        RegisterEventHotKey(
            UInt32(kVK_ANSI_E),
            UInt32(shiftKey | cmdKey),
            identifier,
            GetApplicationEventTarget(),
            0,
            &hotKey
        )

        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard event.keyCode == UInt16(kVK_ANSI_E), modifiers.contains([.shift, .command]) else { return }
            DispatchQueue.main.async {
                self?.toggleLauncher()
            }
        }
    }
}

private final class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        orderOut(nil)
    }
}
