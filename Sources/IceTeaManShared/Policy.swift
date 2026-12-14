public enum PowerSource: String, Codable, Sendable {
    case ac
    case battery
}

public struct PowerSnapshot: Codable, Equatable, Sendable {
    public var source: PowerSource
    public var batteryPercent: Int?
    public var lidClosed: Bool

    public init(source: PowerSource, batteryPercent: Int?, lidClosed: Bool) {
        self.source = source
        self.batteryPercent = batteryPercent
        self.lidClosed = lidClosed
    }
}

public enum Reason: String, Codable, Sendable {
    case disabled
    case onAC
    case batteryAboveThreshold
    case batteryBelowThreshold
    case batteryUnknown
}

public struct Decision: Equatable, Sendable {
    public var sleepDisabled: Bool
    public var sleepNow: Bool
    public var reason: Reason

    public init(sleepDisabled: Bool, sleepNow: Bool, reason: Reason) {
        self.sleepDisabled = sleepDisabled
        self.sleepNow = sleepNow
        self.reason = reason
    }
}

public enum Policy {
    public static func decide(_ power: PowerSnapshot, _ settings: Settings) -> Decision {
        guard settings.enabled else {
            return Decision(sleepDisabled: false, sleepNow: false, reason: .disabled)
        }
        if power.source == .ac {
            return Decision(sleepDisabled: true, sleepNow: false, reason: .onAC)
        }
        guard let percent = power.batteryPercent else {
            return allowSleep(power, reason: .batteryUnknown)
        }
        if percent >= settings.batteryThreshold {
            return Decision(sleepDisabled: true, sleepNow: false, reason: .batteryAboveThreshold)
        }
        return allowSleep(power, reason: .batteryBelowThreshold)
    }

    private static func allowSleep(_ power: PowerSnapshot, reason: Reason) -> Decision {
        // Re-enabling sleep while the lid is already shut does not trigger clamshell sleep on its own.
        Decision(sleepDisabled: false, sleepNow: power.lidClosed, reason: reason)
    }
}
