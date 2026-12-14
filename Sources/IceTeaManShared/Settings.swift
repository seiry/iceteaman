import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public static let defaultThreshold = 60
    public static let thresholdRange = 0...100

    public var enabled: Bool
    public var batteryThreshold: Int {
        didSet { batteryThreshold = Self.clamp(batteryThreshold) }
    }

    public init(enabled: Bool = true, batteryThreshold: Int = Settings.defaultThreshold) {
        self.enabled = enabled
        self.batteryThreshold = Self.clamp(batteryThreshold)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            enabled: try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true,
            batteryThreshold: try container.decodeIfPresent(Int.self, forKey: .batteryThreshold) ?? Self.defaultThreshold
        )
    }

    public static func decode(_ data: Data?) -> Settings {
        guard let data, let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return Settings() }
        return settings
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, thresholdRange.lowerBound), thresholdRange.upperBound)
    }
}
