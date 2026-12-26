import Foundation

// MARK: - PresetSlot

/// One preset slot as a list row. The id follows the slot's contents rather than its position,
/// so a row keeps its identity when it is dragged to a new place.
struct PresetSlot: Identifiable, Equatable {
    let id: String
    let index: Int
    let preset: StationPreset?

    /// The number shown on the matching button on the Radio tab.
    var number: Int { index + 1 }

    static func slots(for presets: [StationPreset?]) -> [PresetSlot] {
        // Two slots can hold the same preset, or both be empty, so repeats are numbered.
        var seen: [String: Int] = [:]
        return presets.enumerated().map { index, preset in
            let content = preset.map { "\($0.stationId):\($0.year)" } ?? "empty"
            let repeatCount = seen[content, default: 0]
            seen[content] = repeatCount + 1
            return PresetSlot(id: "\(content)#\(repeatCount)", index: index, preset: preset)
        }
    }
}
