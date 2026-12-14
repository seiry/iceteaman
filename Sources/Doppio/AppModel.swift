import AppKit
import DoppioShared
import ServiceManagement

final class AppModel {
    private static let refreshInterval: TimeInterval = 15

    private let client = HelperClient()
    private var observers: [(HelperState) -> Void] = []
    private var timer: Timer?
    private lazy var changes = PowerChangeMonitor { [weak self] _ in self?.refreshSoon() }
    private(set) var state: HelperState = .notInstalled
    private(set) var hasLoaded = false

    var status: HelperStatus? {
        if case let .running(status) = state { return status }
        return nil
    }

    var isHelperRegistered: Bool {
        client.registration == .enabled || client.registration == .requiresApproval
    }

    var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func observe(_ observer: @escaping (HelperState) -> Void) {
        observers.append(observer)
        observer(state)
    }

    func startRefreshing() {
        _ = client.reregisterIfHelperChanged()
        changes.start()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func refresh() {
        client.fetchState { [weak self] in self?.publish($0) }
    }

    /// The helper gets the same notification; asking at once could race it and show the old state.
    private func refreshSoon() {
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.refresh() }
    }

    func update(_ change: (inout Settings) -> Void) {
        guard var settings = status?.settings else { return }
        change(&settings)
        client.apply(settings) { [weak self] in self?.publish($0) }
    }

    func installHelper() throws {
        if case .unreachable = state { try? client.uninstall() }
        defer { refresh() }
        try client.install()
        if client.registration == .requiresApproval { client.openApprovalSettings() }
    }

    func uninstallHelper() throws {
        defer { refresh() }
        try client.uninstall()
    }

    func openApprovalSettings() {
        client.openApprovalSettings()
    }

    func setLaunchesAtLogin(_ enabled: Bool) throws {
        defer { publish(state) }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    func openLog() {
        let today = LogRetention.currentFile()
        NSWorkspace.shared.open(FileManager.default.fileExists(atPath: today.path) ? today : LogRetention.directory)
    }

    private func publish(_ state: HelperState) {
        self.state = state
        hasLoaded = true
        observers.forEach { $0(state) }
    }
}
