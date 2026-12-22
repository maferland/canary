import Carbon.HIToolbox
import SwiftUI

@main
struct CanaryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var focusWindow: NSWindow?

    let oauthService = OAuthService()
    let configStore = ConfigStore()
    let pollingService = PollingService()

    let factory = FactoryStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "bird.fill", accessibilityDescription: "Canary")
            button.action = #selector(togglePopover)
            button.target = self
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 380, height: factory.enabled ? 470 : 460)
        popover.behavior = .applicationDefined
        popover.contentViewController = NSHostingController(rootView: menu)

        if factory.enabled {
            pollingService.notificationsEnabled = false
            factory.$feed
                .receive(on: RunLoop.main)
                .sink { [weak self] feed in self?.updateBadge(feed?.decisions.count ?? 0) }
                .store(in: &cancellables)
            factory.start()
        } else if oauthService.isAuthenticated {
            pollingService.start(configStore: configStore)
        }

        pollingService.$repoStatuses
            .receive(on: RunLoop.main)
            .sink { [weak self] statuses in
                guard self?.factory.enabled == false else { return }
                self?.updateBadge(statuses.reduce(0) { $0 + $1.issueCount })
            }
            .store(in: &cancellables)

        oauthService.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if (!self.factory.enabled || self.pollingService.notificationsEnabled) && self.oauthService.isAuthenticated {
                    self.pollingService.start(configStore: self.configStore)
                }
            }
            .store(in: &cancellables)

        if factory.enabled && !CommandLine.arguments.contains("--background") {
            DispatchQueue.main.async { [weak self] in self?.showWindow() }
        }

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == UInt16(kVK_Escape) && self?.popover.isShown == true {
                self?.popover.performClose(nil)
                return nil
            }
            return event
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if factory.enabled {
            showWindow()
        } else if !popover.isShown {
            togglePopover()
        }
        return true
    }

    private var menu: some View {
        MenuBarView(factory: factory)
            .environmentObject(oauthService)
            .environmentObject(configStore)
            .environmentObject(pollingService)
    }

    private func showWindow() {
        popover.performClose(nil)
        if focusWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: menu))
            window.title = "Canary · Factory"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            focusWindow = window
        }
        factory.refresh()
        focusWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private var cancellables: Set<AnyCancellable> = []

    private func updateBadge(_ count: Int) {
        guard let button = statusItem.button else { return }
        button.title = count > 0 ? " \(count)" : ""
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if let focusWindow, focusWindow.isVisible {
            focusWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            factory.refresh()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            if factory.enabled && !popover.isShown {
                showWindow()
            } else {
                popover.contentViewController?.view.window?.makeKey()
            }
        }
    }
}

import Combine
private typealias AnyCancellable = Combine.AnyCancellable
