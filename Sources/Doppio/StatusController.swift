import AppKit
import DoppioShared

final class StatusController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let showSettings: () -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let helperItem = NSMenuItem(title: "", action: #selector(helperAction), keyEquivalent: "")
    private let enabledItem = NSMenuItem(title: localized("menu.toggle"), action: #selector(toggleEnabled), keyEquivalent: "")
    private let floorItem = NSMenuItem(title: "", action: #selector(openSettings), keyEquivalent: "")

    init(model: AppModel, showSettings: @escaping () -> Void) {
        self.model = model
        self.showSettings = showSettings
        super.init()
        statusItem.autosaveName = "Doppio"
        buildMenu()
        model.observe { [weak self] _ in self?.render() }
    }

    func menuWillOpen(_ menu: NSMenu) {
        model.refresh()
    }

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false
        stateItem.isEnabled = false
        let settings = NSMenuItem(title: localized("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        let quit = NSMenuItem(title: localized("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in [helperItem, enabledItem, floorItem, settings] {
            item.target = self
        }
        [stateItem, helperItem, .separator(), enabledItem, floorItem, .separator(), settings, quit].forEach(menu.addItem)
        statusItem.menu = menu
    }

    private func render() {
        let state = model.state
        let status = model.status
        stateItem.title = StatusText.menuLine(for: state)
        enabledItem.isEnabled = status != nil
        enabledItem.state = status?.settings.enabled == true ? .on : .off
        floorItem.isHidden = status == nil
        if let status {
            floorItem.title = localized("menu.floor", status.settings.batteryThreshold)
            floorItem.isEnabled = status.settings.enabled
        }

        switch state {
        case .notInstalled:
            helperItem.title = localized("menu.installHelper")
        case .needsApproval:
            helperItem.title = localized("menu.approveHelper")
        case .unreachable:
            helperItem.title = localized("menu.reinstallHelper")
        case .running:
            break
        }
        helperItem.isHidden = status != nil

        let awake = status?.sleepDisabled == true
        let image = NSImage(systemSymbolName: awake ? "cup.and.saucer.fill" : "cup.and.saucer",
                            accessibilityDescription: localized(awake ? "accessibility.awake" : "accessibility.sleepAllowed"))
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.appearsDisabled = status == nil
        statusItem.button?.toolTip = StatusText.headline(for: state)
    }

    @objc private func toggleEnabled() {
        model.update { $0.enabled.toggle() }
    }

    @objc private func helperAction() {
        if case .needsApproval = model.state {
            model.openApprovalSettings()
            return
        }
        do {
            try model.installHelper()
        } catch {
            Alerts.present(localized("error.install"), error)
        }
    }

    @objc private func openSettings() {
        showSettings()
    }
}

enum Alerts {
    static func present(_ title: String, _ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
