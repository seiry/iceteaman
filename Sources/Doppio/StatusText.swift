import DoppioShared

enum StatusText {
    static func headline(for state: HelperState) -> String {
        switch state {
        case .notInstalled:
            return "Helper not installed"
        case .needsApproval:
            return "Helper waiting for approval"
        case let .unreachable(message):
            return "Helper unreachable: \(message)"
        case let .running(status):
            return headline(for: status)
        }
    }

    private static func headline(for status: HelperStatus) -> String {
        let threshold = status.settings.batteryThreshold
        let percent = status.power.batteryPercent.map { "\($0)%" } ?? "unknown"
        let text: String
        switch status.reason {
        case .disabled:
            text = "Off: Mac sleeps normally"
        case .onAC:
            text = "Awake: on power adapter"
        case .batteryAboveThreshold:
            text = "Awake: battery \(percent), floor \(threshold)%"
        case .batteryBelowThreshold:
            text = "Sleep allowed: battery \(percent) below \(threshold)%"
        case .batteryUnknown:
            text = "Sleep allowed: battery level unknown"
        }
        let expected = Policy.decide(status.power, status.settings).sleepDisabled
        return status.sleepDisabled == expected ? text : "\(text) (not applied yet)"
    }
}
