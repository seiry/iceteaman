import Foundation

@objc public protocol HelperProtocol {
    func fetchStatus(reply: @escaping (Data?) -> Void)
    func applySettings(_ settings: Data, reply: @escaping (Data?) -> Void)
}

public struct HelperStatus: Codable, Equatable, Sendable {
    public var settings: Settings
    public var power: PowerSnapshot
    public var sleepDisabled: Bool
    public var reason: Reason
    public var helperVersion: String

    public init(settings: Settings, power: PowerSnapshot, sleepDisabled: Bool, reason: Reason, helperVersion: String) {
        self.settings = settings
        self.power = power
        self.sleepDisabled = sleepDisabled
        self.reason = reason
        self.helperVersion = helperVersion
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    public static func decode(_ data: Data?) -> HelperStatus? {
        data.flatMap { try? JSONDecoder().decode(HelperStatus.self, from: $0) }
    }
}
