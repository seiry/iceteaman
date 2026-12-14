import DoppioShared
import Foundation
import IOKit.ps

final class Enforcer {
    private static let pollInterval: TimeInterval = 10

    private let store: SettingsStore
    private let system: SystemPower
    private let log: HelperLog
    private var settings: Settings
    private var lastReason: Reason?
    private var timer: Timer?

    init(store: SettingsStore = SettingsStore(), system: SystemPower = SystemPower(), log: HelperLog = HelperLog()) {
        self.store = store
        self.system = system
        self.log = log
        self.settings = store.load()
    }

    func start() {
        log.write("helper \(DoppioIdentity.version) started, enabled=\(settings.enabled) threshold=\(settings.batteryThreshold)%")
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<Enforcer>.fromOpaque(context).takeUnretainedValue().reconcile()
        }, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
        timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            self?.reconcile()
        }
        reconcile()
    }

    @discardableResult
    func reconcile() -> HelperStatus {
        let power = system.snapshot()
        let decision = Policy.decide(power, settings)
        if decision.reason != lastReason {
            log.write("state \(decision.reason.rawValue): \(describe(power))")
            lastReason = decision.reason
        }
        if system.sleepDisabled() != decision.sleepDisabled {
            do {
                try system.setSleepDisabled(decision.sleepDisabled)
                log.write("disablesleep \(decision.sleepDisabled ? 1 : 0)")
            } catch {
                log.write("failed to set disablesleep: \(error)")
            }
        }
        if decision.sleepNow {
            log.write("lid closed below threshold, requesting sleep")
            do { try system.sleepNow() } catch { log.write("failed to sleep: \(error)") }
        }
        return HelperStatus(
            settings: settings,
            power: power,
            sleepDisabled: system.sleepDisabled(),
            reason: decision.reason,
            helperVersion: DoppioIdentity.version
        )
    }

    func update(_ newSettings: Settings) throws -> HelperStatus {
        try store.save(newSettings)
        settings = newSettings
        log.write("settings enabled=\(newSettings.enabled) threshold=\(newSettings.batteryThreshold)%")
        return reconcile()
    }

    func relinquish() {
        log.write("helper stopping, restoring normal sleep")
        if system.sleepDisabled() {
            try? system.setSleepDisabled(false)
        }
    }

    private func describe(_ power: PowerSnapshot) -> String {
        let percent = power.batteryPercent.map { "\($0)%" } ?? "unknown"
        return "\(power.source.rawValue), battery \(percent), lid \(power.lidClosed ? "closed" : "open")"
    }
}
