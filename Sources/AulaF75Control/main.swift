import AppKit
import AulaF75Core
import Foundation

private final class ProbeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = ""
    func set(_ s: String) { lock.lock(); value = s; lock.unlock() }
    func get() -> String { lock.lock(); defer { lock.unlock() }; return value }
}

if CommandLine.arguments.contains("--probe-readonly") {
    let sem = DispatchSemaphore(value: 0)
    let box = ProbeBox()
    Task.detached {
        let hid = IOKitHIDTransport()
        let report = await hid.probeReadOnly()
        box.set(report)
        sem.signal()
    }
    sem.wait()
    print(box.get())
    exit(0)
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppController()
    private var windowController: MainWindowController?
    private var pressureSource: DispatchSourceMemoryPressure?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let env = ProcessInfo.processInfo.environment
        if env["AULA_F75_DEMO"] == "1" {
            if env["AULA_F75_APPEARANCE"] == "dark" {
                NSApp.appearance = NSAppearance(named: .darkAqua)
            } else if env["AULA_F75_APPEARANCE"] == "light" {
                NSApp.appearance = NSAppearance(named: .aqua)
            }
        }

        let wc = MainWindowController(model: model)
        windowController = wc
        installMenuBar(for: wc)
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        // React to macOS memory pressure warnings immediately.
        let src = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .global(qos: .utility))
        src.setEventHandler { @Sendable [weak self] in
            Task { @MainActor in
                self?.model.releaseIdleMemory()
            }
        }
        src.resume()
        pressureSource = src

        Task { @MainActor in
            await self.model.refresh()
        }

        if env["AULA_F75_DEMO"] == "1", let snapPath = env["AULA_F75_SNAPSHOT"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                Task { @MainActor in
                    if let win = self?.windowController?.window {
                        Snapshot.write(window: win, to: snapPath)
                    }
                    NSApp.terminate(nil)
                }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationDidResignActive(_ notification: Notification) {
        model.releaseIdleMemory()
    }

    private func installMenuBar(for wc: MainWindowController) {
        let mainMenu = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Aula F75 Control", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Aula F75 Control", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Quit Aula F75 Control", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // Keyboard menu
        let kbItem = NSMenuItem()
        let kbMenu = NSMenu(title: "Keyboard")
        let refreshItem = NSMenuItem(title: "Refresh from Keyboard", action: #selector(MainWindowController.refreshClicked), keyEquivalent: "r")
        refreshItem.target = wc
        let applyItem = NSMenuItem(title: "Apply Changes", action: #selector(MainWindowController.applyClicked), keyEquivalent: "s")
        applyItem.target = wc
        let discardItem = NSMenuItem(title: "Discard Pending Changes", action: #selector(MainWindowController.discardClicked), keyEquivalent: "\u{8}")
        discardItem.target = wc
        discardItem.keyEquivalentModifierMask = .command
        kbMenu.addItem(refreshItem)
        kbMenu.addItem(.separator())
        kbMenu.addItem(applyItem)
        kbMenu.addItem(discardItem)
        kbItem.submenu = kbMenu
        mainMenu.addItem(kbItem)

        // Window menu
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "Window")
        winMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = winMenu
        wc.attachMenuItems(refresh: refreshItem, apply: applyItem, discard: discardItem)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
