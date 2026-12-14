import DoppioShared
import Foundation
import IOKit
import IOKit.ps

enum PmsetError: Error, CustomStringConvertible {
    case failed(arguments: [String], status: Int32, output: String)

    var description: String {
        switch self {
        case let .failed(arguments, status, output):
            return "pmset \(arguments.joined(separator: " ")) exited \(status): \(output)"
        }
    }
}

struct SystemPower {
    func snapshot() -> PowerSnapshot {
        PowerSnapshot(source: powerSource(), batteryPercent: batteryPercent(), lidClosed: rootDomainBool("AppleClamshellState"))
    }

    func sleepDisabled() -> Bool {
        rootDomainBool("SleepDisabled")
    }

    func setSleepDisabled(_ disabled: Bool) throws {
        try pmset(["-a", "disablesleep", disabled ? "1" : "0"])
    }

    func sleepNow() throws {
        try pmset(["sleepnow"])
    }

    private func powerSource() -> PowerSource {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        guard let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return .ac }
        return providing == kIOPSBatteryPowerValue ? .battery : .ac
    }

    private func batteryPercent() -> Int? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for source in sources {
            guard
                let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let current = description[kIOPSCurrentCapacityKey] as? Int,
                let maximum = description[kIOPSMaxCapacityKey] as? Int,
                maximum > 0
            else { continue }
            return Int((Double(current) / Double(maximum) * 100).rounded())
        }
        return nil
    }

    private func rootDomainBool(_ key: String) -> Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        return (value as? Bool) ?? false
    }

    private func pmset(_ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let text = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw PmsetError.failed(arguments: arguments, status: process.terminationStatus, output: text)
        }
    }
}
