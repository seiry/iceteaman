import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var statusController: StatusController?
    private lazy var settingsWindow = SettingsWindowController(model: model)
    private var checkedFirstState = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusController = StatusController(model: model) { [weak self] in self?.settingsWindow.show() }
        model.observe { [weak self] state in self?.showSettingsIfHelperMissing(state) }
        model.startRefreshing()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsWindow.show()
        return true
    }

    private func showSettingsIfHelperMissing(_ state: HelperState) {
        guard model.hasLoaded, !checkedFirstState else { return }
        checkedFirstState = true
        if case .running = state { return }
        settingsWindow.show()
    }
}

let arguments = Array(CommandLine.arguments.dropFirst()).filter { !$0.hasPrefix("-psn_") }
if let command = arguments.first, !command.hasPrefix("-") {
    CommandLineInterface.run(arguments)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
