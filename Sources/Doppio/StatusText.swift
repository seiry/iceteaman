import AppKit
import DoppioShared

enum StatusText {
    static func headline(for state: HelperState) -> String {
        switch state {
        case .notInstalled:
            return localized("status.notInstalled")
        case .needsApproval:
            return localized("status.needsApproval")
        case let .unreachable(message):
            return localized("status.unreachable", message)
        case let .running(status):
            return headline(for: status)
        }
    }

    static func color(for state: HelperState) -> NSColor {
        guard case let .running(status) = state else { return .systemOrange }
        return status.sleepDisabled ? .systemGreen : .secondaryLabelColor
    }

    static func percent(_ status: HelperStatus) -> String {
        status.power.batteryPercent.map { "\($0)%" } ?? localized("status.unknownPercent")
    }

    private static func headline(for status: HelperStatus) -> String {
        let threshold = status.settings.batteryThreshold
        let text: String
        switch status.reason {
        case .disabled:
            text = localized("status.disabled")
        case .onAC:
            text = localized("status.onAC")
        case .batteryAboveThreshold:
            text = localized("status.aboveThreshold", percent(status), threshold)
        case .batteryBelowThreshold:
            text = localized("status.belowThreshold", percent(status), threshold)
        case .batteryUnknown:
            text = localized("status.batteryUnknown")
        }
        let expected = Policy.decide(status.power, status.settings).sleepDisabled
        return status.sleepDisabled == expected ? text : localized("status.notApplied", text)
    }
}
