import IceTeaManShared
import Foundation

final class Enforcer {
    private static let pollInterval: TimeInterval = 10
    private static let heartbeatInterval: TimeInterval = 5 * 60

    private let store: SettingsStore
    private let system: SystemPower
    private let log: HelperLog
    private var settings: Settings
    private var lastReason: Reason?
    private var lastObservation: PowerObservation?
    private var expectedSleepDisabled: Bool?
    private var timers: [Timer] = []
    private lazy var powerEvents = SystemPowerEvents { [weak self] in self?.handle($0) }
    private lazy var changes = PowerChangeMonitor { [weak self] in self?.reconcile(trigger: $0.rawValue) }

    init(store: SettingsStore = SettingsStore(), system: SystemPower = SystemPower(), log: HelperLog) {
        self.store = store
        self.system = system
        self.log = log
        self.settings = store.load()
    }

    func start() {
        log.write(.start, "helper \(AppIdentity.version) pid=\(getpid()) macOS=\(ProcessInfo.processInfo.operatingSystemVersionString) model=\(hardwareModel())")
        log.write(.start, "settings \(describe(settings)) from \(store.url.path)")
        changes.start()
        if !powerEvents.start() {
            log.write(.error, "could not register for system sleep/wake notifications")
        }
        timers = [
            Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
                self?.reconcile(trigger: "poll")
            },
            Timer.scheduledTimer(withTimeInterval: Self.heartbeatInterval, repeats: true) { [weak self] _ in
                self?.heartbeat()
            },
        ]
        reconcile(trigger: "start")
    }

    @discardableResult
    func reconcile(trigger: String) -> HelperStatus {
        let observation = system.observation()
        noteChanges(observation, trigger: trigger)
        noteExternalChange(observation)

        let power = PowerSnapshot(source: observation.source, batteryPercent: observation.batteryPercent, lidClosed: observation.lidClosed)
        let decision = Policy.decide(power, settings)
        if decision.reason != lastReason {
            log.write(.decision, "\(lastReason?.rawValue ?? "none") -> \(decision.reason.rawValue): want SleepDisabled=\(flag(decision.sleepDisabled)) (threshold \(settings.batteryThreshold)%, enabled \(settings.enabled))")
            lastReason = decision.reason
        }
        if observation.sleepDisabled != decision.sleepDisabled {
            apply(decision, was: observation.sleepDisabled)
        }
        expectedSleepDisabled = decision.sleepDisabled
        if decision.sleepNow {
            log.write(.apply, "lid closed and \(decision.reason.rawValue), requesting sleep now: \(observation.summary)")
            do { try system.sleepNow() } catch { log.write(.error, "pmset sleepnow failed: \(error)") }
        }
        return HelperStatus(
            settings: settings,
            power: power,
            sleepDisabled: system.sleepDisabled(),
            reason: decision.reason,
            helperVersion: AppIdentity.version
        )
    }

    func update(_ newSettings: Settings, clientPID: pid_t) throws -> HelperStatus {
        try store.save(newSettings)
        log.write(.settings, "\(describe(settings)) -> \(describe(newSettings)) by pid \(clientPID)")
        settings = newSettings
        return reconcile(trigger: "settings change")
    }

    func relinquish(signal: String) {
        log.write(.stop, "received \(signal), restoring normal sleep: \(system.observation().summary)")
        if system.sleepDisabled() {
            do { try system.setSleepDisabled(false) } catch { log.write(.error, "could not restore sleep: \(error)") }
        }
    }

    private func apply(_ decision: Decision, was current: Bool) {
        do {
            try system.setSleepDisabled(decision.sleepDisabled)
        } catch {
            log.write(.error, "pmset disablesleep \(flag(decision.sleepDisabled)) failed: \(error)")
            return
        }
        let readBack = system.sleepDisabled()
        if readBack == decision.sleepDisabled {
            log.write(.apply, "SleepDisabled \(flag(current)) -> \(flag(readBack)) (\(decision.reason.rawValue))")
        } else {
            log.write(.error, "pmset disablesleep \(flag(decision.sleepDisabled)) ran but SleepDisabled reads \(flag(readBack))")
        }
    }

    private func noteChanges(_ observation: PowerObservation, trigger: String) {
        let changed = observation.changedFields(from: lastObservation)
        lastObservation = observation
        guard !changed.isEmpty else { return }
        log.write(.observe, "\(observation.summary) changed=\(changed.joined(separator: ",")) trigger=\(trigger)")
    }

    private func noteExternalChange(_ observation: PowerObservation) {
        guard let expected = expectedSleepDisabled, observation.sleepDisabled != expected else { return }
        log.write(.external, "SleepDisabled is \(flag(observation.sleepDisabled)) but the helper set \(flag(expected)); another process changed it (Amphetamine, a sleep tool, or a manual pmset). Restoring.")
    }

    private func heartbeat() {
        let observation = system.observation()
        lastObservation = observation
        log.write(.heartbeat, "\(observation.summary) state=\(lastReason?.rawValue ?? "none") \(describe(settings))")
    }

    private func handle(_ message: SystemPowerMessage) {
        let observation = system.observation()
        switch message {
        case .canSystemSleep:
            log.write(.power, "system asks whether it may idle sleep: \(observation.summary)")
        case .systemWillSleep:
            log.write(.power, "SYSTEM WILL SLEEP (last sleep reason: \(system.lastSleepReason())): \(observation.summary)")
        case .systemWillNotSleep:
            log.write(.power, "system will not sleep after all")
        case .systemWillPowerOn:
            log.write(.power, "system is waking")
        case .systemHasPoweredOn:
            log.write(.power, "SYSTEM WOKE (wake reason: \(system.wakeReason())): \(observation.summary)")
            reconcile(trigger: "wake")
        case .systemWillRestart:
            log.write(.power, "system will restart")
        case .systemWillPowerOff:
            log.write(.power, "system will power off")
        }
    }

    private func describe(_ settings: Settings) -> String {
        "enabled=\(settings.enabled) threshold=\(settings.batteryThreshold)%"
    }

    private func flag(_ value: Bool) -> Int { value ? 1 : 0 }

    private func hardwareModel() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }
}
