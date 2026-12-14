import Foundation
import Testing
@testable import IceTeaManShared

struct ObservationTests {
    let base = PowerObservation(
        source: .ac, batteryPercent: 80, charging: false, lidClosed: false,
        clamshellCausesSleep: false, sleepDisabled: true, thermalState: "nominal"
    )

    @Test func firstObservationReportsEveryField() {
        #expect(base.changedFields(from: nil) == PowerObservation.fieldNames)
    }

    @Test func identicalObservationReportsNothing() {
        #expect(base.changedFields(from: base).isEmpty)
    }

    @Test func todaysIncidentShowsLidDisplayAndSleepFlagTogether() {
        var incident = base
        incident.lidClosed = true
        incident.clamshellCausesSleep = true
        incident.sleepDisabled = false
        #expect(incident.changedFields(from: base) == ["lid", "clamshellCausesSleep", "sleepDisabled"])
    }

    @Test func batteryAndPowerSourceChangesAreReported() {
        var unplugged = base
        unplugged.source = .battery
        unplugged.batteryPercent = nil
        #expect(unplugged.changedFields(from: base) == ["source", "battery"])
    }

    @Test func summaryNamesEveryValue() {
        #expect(base.summary == "source=ac battery=80% charging=no lid=open clamshellCausesSleep=no SleepDisabled=1 thermal=nominal")
    }
}

struct LogRetentionTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let directory = URL(fileURLWithPath: "/Library/Logs/IceTeaMan")
    let day: TimeInterval = 24 * 60 * 60

    private func file(_ name: String, age: TimeInterval) -> LogRetention.File {
        LogRetention.File(url: directory.appendingPathComponent(name), modified: now.addingTimeInterval(-age))
    }

    @Test func deletesLogsOlderThanThreeDaysAndKeepsNewerOnes() {
        let files = [
            file("helper-old.log", age: 3 * day + 60),
            file("helper-recent.log", age: 3 * day - 60),
            file("helper-today.log", age: 0),
        ]
        let expired = LogRetention.expired(files, now: now, maxAge: LogRetention.defaultMaxAge)
        #expect(expired.map(\.lastPathComponent) == ["helper-old.log"])
    }

    @Test func leavesFilesThatAreNotLogsAlone() {
        let files = [file("notes.txt", age: 30 * day), file("helper.log", age: 30 * day)]
        #expect(LogRetention.expired(files, now: now, maxAge: LogRetention.defaultMaxAge).map(\.lastPathComponent) == ["helper.log"])
    }

    @Test func dailyFileNameUsesTheLocalCalendarDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let utcEveningShanghaiNextMorning = Date(timeIntervalSince1970: 1_800_000_000 + 12 * 3600)
        #expect(LogRetention.fileName(for: utcEveningShanghaiNextMorning, calendar: calendar) == "helper-2027-01-16.log")
    }
}
