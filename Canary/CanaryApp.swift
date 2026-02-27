import SwiftUI

@main
struct CanaryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No visible scenes — everything lives in the menu bar popover
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!

    let oauthService = OAuthService()
    let configStore = ConfigStore()
    let pollingService = PollingService()

    private var issueCountObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "bird.fill", accessibilityDescription: "Canary")
            button.action = #selector(togglePopover)
            button.target = self
        }

        let contentView = MenuBarView()
            .environmentObject(oauthService)
            .environmentObject(configStore)
            .environmentObject(pollingService)

        popover = NSPopover()
        popover.contentSize = NSSize(width: 380, height: 460)
        popover.behavior = .applicationDefined
        popover.contentViewController = NSHostingController(rootView: contentView)

        // Start polling once authenticated
        if oauthService.isAuthenticated {
            pollingService.start(configStore: configStore)
        }

        // Update badge when issue count changes
        pollingService.$repoStatuses
            .receive(on: RunLoop.main)
            .sink { [weak self] statuses in
                self?.updateBadge(statuses.reduce(0) { $0 + $1.issueCount })
            }
            .store(in: &cancellables)

        // Start polling when auth completes
        oauthService.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.oauthService.isAuthenticated {
                    self.pollingService.start(configStore: self.configStore)
                }
            }
            .store(in: &cancellables)

        // Close on Escape key
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.popover.performClose(nil)
                return nil
            }
            return event
        }
    }

    private var cancellables: Set<AnyCancellable> = []

    private func updateBadge(_ count: Int) {
        guard let button = statusItem.button else { return }
        button.title = count > 0 ? " \(count)" : ""
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}

import Combine
private typealias AnyCancellable = Combine.AnyCancellable
