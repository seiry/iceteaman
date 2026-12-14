import Foundation
import Testing
@testable import IceTeaManShared

struct PolicyTests {
    let settings = Settings(enabled: true, batteryThreshold: 60)

    private func decide(_ source: PowerSource, _ percent: Int?, lidClosed: Bool, _ settings: Settings? = nil) -> Decision {
        Policy.decide(PowerSnapshot(source: source, batteryPercent: percent, lidClosed: lidClosed), settings ?? self.settings)
    }

    @Test func onACStaysAwakeEvenWithLidClosedAndLowBattery() {
        #expect(decide(.ac, 5, lidClosed: true) == Decision(sleepDisabled: true, sleepNow: false, reason: .onAC))
    }

    @Test func onACWithUnknownPercentStaysAwake() {
        #expect(decide(.ac, nil, lidClosed: true).sleepDisabled)
    }

    @Test func batteryExactlyAtThresholdStaysAwake() {
        #expect(decide(.battery, 60, lidClosed: true) == Decision(sleepDisabled: true, sleepNow: false, reason: .batteryAboveThreshold))
    }

    @Test func batteryAboveThresholdWithLidClosedStaysAwake() {
        #expect(decide(.battery, 85, lidClosed: true).sleepDisabled)
    }

    @Test func batteryBelowThresholdWithLidOpenAllowsSleepWithoutForcingIt() {
        #expect(decide(.battery, 59, lidClosed: false) == Decision(sleepDisabled: false, sleepNow: false, reason: .batteryBelowThreshold))
    }

    @Test func batteryBelowThresholdWithLidClosedForcesSleep() {
        #expect(decide(.battery, 40, lidClosed: true) == Decision(sleepDisabled: false, sleepNow: true, reason: .batteryBelowThreshold))
    }

    @Test func unknownBatteryPercentFailsTowardsSleeping() {
        #expect(decide(.battery, nil, lidClosed: false) == Decision(sleepDisabled: false, sleepNow: false, reason: .batteryUnknown))
        #expect(decide(.battery, nil, lidClosed: true).sleepNow)
    }

    @Test func disabledAllowsSleepAndNeverForcesIt() {
        let off = Settings(enabled: false, batteryThreshold: 60)
        #expect(decide(.battery, 10, lidClosed: true, off) == Decision(sleepDisabled: false, sleepNow: false, reason: .disabled))
        #expect(decide(.ac, 100, lidClosed: true, off) == Decision(sleepDisabled: false, sleepNow: false, reason: .disabled))
    }

    @Test func thresholdZeroKeepsAwakeOnBatteryUntilEmpty() {
        #expect(decide(.battery, 0, lidClosed: true, Settings(enabled: true, batteryThreshold: 0)).sleepDisabled)
    }

    @Test func thresholdHundredAllowsSleepAsSoonAsBatteryDrops() {
        let strict = Settings(enabled: true, batteryThreshold: 100)
        #expect(decide(.battery, 100, lidClosed: false, strict).sleepDisabled)
        #expect(!decide(.battery, 99, lidClosed: false, strict).sleepDisabled)
    }
}

struct SettingsTests {
    @Test func missingFileGivesDefaults() {
        #expect(Settings.decode(nil) == Settings(enabled: true, batteryThreshold: 60))
    }

    @Test func corruptFileGivesDefaults() {
        #expect(Settings.decode(Data("{not json".utf8)) == Settings())
    }

    @Test func outOfRangeThresholdIsClamped() {
        #expect(Settings.decode(Data(#"{"enabled":true,"batteryThreshold":150}"#.utf8)).batteryThreshold == 100)
        #expect(Settings.decode(Data(#"{"enabled":true,"batteryThreshold":-5}"#.utf8)).batteryThreshold == 0)
        #expect(Settings(enabled: true, batteryThreshold: 250).batteryThreshold == 100)
    }

    @Test func missingFieldsFallBackToDefaults() {
        #expect(Settings.decode(Data(#"{"enabled":false}"#.utf8)) == Settings(enabled: false, batteryThreshold: 60))
    }

    @Test func roundTripsThroughJSON() throws {
        let original = Settings(enabled: false, batteryThreshold: 35)
        #expect(Settings.decode(try original.encoded()) == original)
    }
}
