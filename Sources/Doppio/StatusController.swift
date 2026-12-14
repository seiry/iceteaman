import AppKit
import DoppioShared
import ServiceManagement

final class StatusController: NSObject, NSMenuDelegate {
    private static let refreshInterval: TimeInterval = 15

    private let client = HelperClient()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let headlineItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let enabledItem = NSMenuItem(title: "Keep Mac Awake", action: #selector(toggleEnabled), keyEquivalent: "")
    private let sliderItem = NSMenuItem()
    private let sliderView = ThresholdSliderView()
    private let helperItem = NSMenuItem(title: "", action: #selector(helperAction), keyEquivalent: "")
    private let uninstallItem = NSMenuItem(title: "Uninstall Helper", action: #selector(uninstallHelper), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private var state: HelperState = .notInstalled
    private var refreshTimer: Timer?

    override init() {
        super.init()
        buildMenu()
        render()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false
        headlineItem.isEnabled = false
        sliderItem.view = sliderView
        sliderView.onCommit = { [weak self] threshold in self?.commitThreshold(threshold) }
        for item in [enabledItem, helperItem, uninstallItem, loginItem] {
            item.target = self
        }
        let about = NSMenuItem(title: "About Doppio", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        let quit = NSMenuItem(title: "Quit Doppio", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        [headlineItem, .separator(), enabledItem, sliderItem, .separator(), helperItem, uninstallItem, loginItem,
         .separator(), about, quit].forEach(menu.addItem)
        statusItem.menu = menu
    }

    private func refresh() {
        client.fetchState { [weak self] state in
            self?.state = state
            self?.render()
        }
    }

    private func render() {
        headlineItem.title = StatusText.headline(for: state)
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off

        let status: HelperStatus?
        if case let .running(running) = state { status = running } else { status = nil }
        enabledItem.isEnabled = status != nil
        enabledItem.state = status?.settings.enabled == true ? .on : .off
        sliderView.isEnabled = status?.settings.enabled == true
        if let status { sliderView.threshold = status.settings.batteryThreshold }

        switch state {
        case .notInstalled:
            helperItem.title = "Install Helper…"
            helperItem.isEnabled = true
        case .needsApproval:
            helperItem.title = "Approve Helper in System Settings…"
            helperItem.isEnabled = true
        case .unreachable:
            helperItem.title = "Reinstall Helper…"
            helperItem.isEnabled = true
        case .running:
            helperItem.title = "Helper running"
            helperItem.isEnabled = false
        }
        uninstallItem.isHidden = client.registration == .notRegistered || client.registration == .notFound

        let awake = status?.sleepDisabled == true
        let image = NSImage(systemSymbolName: awake ? "cup.and.saucer.fill" : "cup.and.saucer",
                            accessibilityDescription: awake ? "Doppio: keeping Mac awake" : "Doppio: sleep allowed")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.appearsDisabled = status == nil
        statusItem.button?.toolTip = headlineItem.title
    }

    private func apply(_ change: (inout Settings) -> Void) {
        guard case let .running(status) = state else { return }
        var settings = status.settings
        change(&settings)
        client.apply(settings) { [weak self] state in
            self?.state = state
            self?.render()
        }
    }

    private func commitThreshold(_ threshold: Int) {
        apply { $0.batteryThreshold = threshold }
    }

    @objc private func toggleEnabled() {
        apply { $0.enabled.toggle() }
    }

    @objc private func helperAction() {
        switch state {
        case .needsApproval:
            client.openApprovalSettings()
        case .unreachable:
            try? client.uninstall()
            installHelper()
        default:
            installHelper()
        }
    }

    private func installHelper() {
        do {
            try client.install()
        } catch {
            presentError("Could not install the helper", error)
        }
        if client.registration == .requiresApproval {
            client.openApprovalSettings()
        }
        refresh()
    }

    @objc private func uninstallHelper() {
        do {
            try client.uninstall()
        } catch {
            presentError("Could not uninstall the helper", error)
        }
        refresh()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            presentError("Could not change Launch at Login", error)
        }
        render()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "Keeps your Mac awake on power, lid open or closed."),
        ])
    }

    private func presentError(_ title: String, _ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
