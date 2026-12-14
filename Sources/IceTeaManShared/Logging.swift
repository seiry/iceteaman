import Foundation

public struct PowerObservation: Equatable, Sendable {
    public static let fieldNames = ["source", "battery", "charging", "lid", "clamshellCausesSleep", "sleepDisabled", "thermal"]

    public var source: PowerSource
    public var batteryPercent: Int?
    public var charging: Bool
    public var lidClosed: Bool
    public var clamshellCausesSleep: Bool
    public var sleepDisabled: Bool
    public var thermalState: String

    public init(source: PowerSource, batteryPercent: Int?, charging: Bool, lidClosed: Bool,
                clamshellCausesSleep: Bool, sleepDisabled: Bool, thermalState: String) {
        self.source = source
        self.batteryPercent = batteryPercent
        self.charging = charging
        self.lidClosed = lidClosed
        self.clamshellCausesSleep = clamshellCausesSleep
        self.sleepDisabled = sleepDisabled
        self.thermalState = thermalState
    }

    public func changedFields(from previous: PowerObservation?) -> [String] {
        guard let previous else { return Self.fieldNames }
        let comparisons: [(String, Bool)] = [
            ("source", source != previous.source),
            ("battery", batteryPercent != previous.batteryPercent),
            ("charging", charging != previous.charging),
            ("lid", lidClosed != previous.lidClosed),
            ("clamshellCausesSleep", clamshellCausesSleep != previous.clamshellCausesSleep),
            ("sleepDisabled", sleepDisabled != previous.sleepDisabled),
            ("thermal", thermalState != previous.thermalState),
        ]
        return comparisons.filter(\.1).map(\.0)
    }

    public var summary: String {
        let battery = batteryPercent.map { "\($0)%" } ?? "unknown"
        return [
            "source=\(source.rawValue)",
            "battery=\(battery)",
            "charging=\(charging ? "yes" : "no")",
            "lid=\(lidClosed ? "closed" : "open")",
            "clamshellCausesSleep=\(clamshellCausesSleep ? "yes" : "no")",
            "SleepDisabled=\(sleepDisabled ? 1 : 0)",
            "thermal=\(thermalState)",
        ].joined(separator: " ")
    }
}

public enum LogRetention {
    public static let defaultMaxAge: TimeInterval = 3 * 24 * 60 * 60
    public static let directory = URL(fileURLWithPath: "/Library/Logs/IceTeaMan")

    public struct File: Sendable {
        public var url: URL
        public var modified: Date

        public init(url: URL, modified: Date) {
            self.url = url
            self.modified = modified
        }
    }

    public static func expired(_ files: [File], now: Date, maxAge: TimeInterval) -> [URL] {
        files
            .filter { $0.url.pathExtension == "log" && now.timeIntervalSince($0.modified) > maxAge }
            .map(\.url)
    }

    public static func fileName(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "helper-%04d-%02d-%02d.log", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public static func currentFile(now: Date = Date()) -> URL {
        directory.appendingPathComponent(fileName(for: now))
    }
}
