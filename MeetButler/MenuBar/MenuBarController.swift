import AppKit
import SwiftUI

final class MenuBarController: NSObject {

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover    = NSPopover()
    private var eventMonitor: Any?

    override init() {
        super.init()
        setupStatusItem()
        setupPopover()
    }

    // MARK: - Setup

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "MeetButler")
        button.imagePosition = .imageOnly
        button.action = #selector(togglePopover)
        button.target = self
    }

    private func setupPopover() {
        popover.behavior     = .transient
        popover.animates     = true
        popover.contentViewController = NSHostingController(rootView: MenuBarPopoverView())
    }


    // MARK: - Popover

    @objc private func togglePopover() {
        popover.isShown ? closePopover() : openPopover()
    }

    func openPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        eventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            DispatchQueue.main.async { self?.closePopover() }
        }
    }

    func closePopover() {
        popover.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

}
