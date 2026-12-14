import IceTeaManShared
import Foundation

enum CommandLineInterface {
    static let usage = """
    usage: IceTeaMan <command>
      status               show helper and power state
      install-helper       register the background helper (may need approval in System Settings)
      uninstall-helper     unregister the helper and restore normal sleep
      enable | disable     turn keeping awake on or off
      threshold <0-100>    stay awake on battery down to this percentage
    """

    static func run(_ arguments: [String]) -> Never {
        let client = HelperClient()
        let command = arguments.first ?? "help"
        switch command {
        case "status":
            client.fetchState { finish($0) }
        case "install-helper":
            attempt { try client.install() }
            print("registration: \(describe(client.registration))")
            exit(client.registration == .enabled ? 0 : 2)
        case "uninstall-helper":
            attempt { try client.uninstall() }
            print("registration: \(describe(client.registration))")
            exit(0)
        case "enable", "disable":
            change(client) { $0.enabled = command == "enable" }
        case "threshold":
            guard let value = arguments.dropFirst().first.flatMap(Int.init), Settings.thresholdRange.contains(value) else {
                fail("threshold needs a number from 0 to 100")
            }
            change(client) { $0.batteryThreshold = value }
        default:
            print(usage)
            exit(command == "help" ? 0 : 64)
        }
        dispatchMain()
    }

    private static func change(_ client: HelperClient, _ edit: @escaping (inout Settings) -> Void) {
        client.fetchState { state in
            guard case let .running(status) = state else { finish(state) }
            var settings = status.settings
            edit(&settings)
            client.apply(settings) { finish($0) }
        }
    }

    private static func finish(_ state: HelperState) -> Never {
        print(StatusText.headline(for: state))
        guard case let .running(status) = state else { exit(1) }
        let percent = status.power.batteryPercent.map { "\($0)%" } ?? "unknown"
        print("""
        enabled: \(status.settings.enabled)
        threshold: \(status.settings.batteryThreshold)%
        power: \(status.power.source.rawValue), battery \(percent), lid \(status.power.lidClosed ? "closed" : "open")
        SleepDisabled: \(status.sleepDisabled ? 1 : 0)
        helper: \(status.helperVersion)
        """)
        exit(0)
    }

    private static func attempt(_ body: () throws -> Void) {
        do { try body() } catch { print("error: \(error.localizedDescription)") }
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("error: \(message)\n".utf8))
        exit(64)
    }

    private static func describe(_ status: ServiceManagementStatus) -> String {
        switch status {
        case .notRegistered: return "not registered"
        case .enabled: return "enabled"
        case .requiresApproval: return "requires approval in System Settings → General → Login Items"
        case .notFound: return "not found (is the app in /Applications?)"
        @unknown default: return "unknown"
        }
    }
}
