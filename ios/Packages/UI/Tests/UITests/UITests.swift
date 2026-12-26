import Testing
@testable import UI

@Suite struct SettingsOptionsTests {
    @Test func sleepTimerOptionsMatchSpec() {
        #expect(SleepTimerDuration.allCases.map(\.label) == ["15 min", "30 min", "45 min", "60 min", "90 min"])
        #expect(SleepTimerDuration.defaultValue.label == "30 min")
        #expect(SleepTimerDuration.ninetyMinutes.duration == .seconds(5400))
    }

    @Test func scanTimeOptionsMatchSpec() {
        #expect(ScanTime.allCases.map(\.label) == ["10 sec", "30 sec", "1 min", "5 min", "10 min", "30 min"])
        #expect(ScanTime.defaultValue.label == "10 sec")
        #expect(ScanTime.thirtyMinutes.duration == .seconds(1800))
    }
}

@Suite struct PresetSlotTests {
    private let kya = StationPreset(stationId: "kya", year: 1968)
    private let wabc = StationPreset(stationId: "wabc", year: 1971)

    @Test func slotsKeepOrderAndNumbering() {
        let slots = PresetSlot.slots(for: [kya, nil, wabc])
        #expect(slots.map(\.number) == [1, 2, 3])
        #expect(slots.map(\.preset) == [kya, nil, wabc])
    }

    @Test func repeatedAndEmptySlotsHaveDistinctIds() {
        let slots = PresetSlot.slots(for: [kya, nil, kya, nil, wabc, nil])
        #expect(Set(slots.map(\.id)).count == 6)
    }

    @Test func idFollowsPresetWhenItMoves() {
        let before = PresetSlot.slots(for: [kya, wabc, nil])
        let after = PresetSlot.slots(for: [wabc, nil, kya])
        #expect(before[0].id == after[2].id)
        #expect(before[1].id == after[0].id)
    }
}
