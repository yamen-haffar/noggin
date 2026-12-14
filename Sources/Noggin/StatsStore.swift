// THE NOTEBOOK.
// Holds brain health + energy and the daily work/waste totals,
// and saves them to ~/Library/Application Support/Noggin/state.json.
import Foundation

/// How fast things change, per minute.
enum Rates {
    static let workHealth = 1.5          // real work heals the brain
    static let wasteHealth = -3.0        // wasting time hurts twice as fast
    static let focusWasteMultiplier = 2.0
    static let activeEnergy = -100.0 / 90.0  // 90 min straight at the screen = empty
    static let restEnergy = 6.0          // ~17 min away = full again
}

struct DayRecord: Codable, Identifiable {
    var date: String          // "2026-12-10"
    var work: Double = 0      // seconds
    var waste: Double = 0
    var neutral: Double = 0
    var id: String { date }
}

private struct SavedState: Codable {
    var health: Double = 70
    var energy: Double = 100
    var lastSaved = Date()
    var days: [DayRecord] = []
}

@MainActor
final class StatsStore: ObservableObject {
    @Published var health: Double
    @Published var energy: Double
    @Published var days: [DayRecord]
    @Published var paused = false
    @Published var nowLabel = "…"
    @Published var nowKind: ActivityKind = .neutral

    var onNewDay: ((DayRecord) -> Void)?

    let folder: URL
    var listsURL: URL { folder.appendingPathComponent("lists.json") }
    private var stateURL: URL { folder.appendingPathComponent("state.json") }
    private var secondsSinceSave: Double = 0

    init() {
        folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Noggin", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var state = SavedState()
        if let data = try? Data(contentsOf: folder.appendingPathComponent("state.json")),
           let loaded = try? JSONDecoder().decode(SavedState.self, from: data) {
            state = loaded
        }
        // Time the Mac was off or the app was closed counts as rest.
        let awayMinutes = max(0, Date().timeIntervalSince(state.lastSaved) / 60)
        health = state.health
        energy = min(100, state.energy + awayMinutes * Rates.restEnergy)
        days = state.days
        ensureToday()
    }

    var today: DayRecord { days.last ?? DayRecord(date: Self.dayKey()) }

    /// Called every few seconds with what you were doing.
    func record(_ kind: ActivityKind, seconds dt: Double, inFocus: Bool) {
        ensureToday()
        let minutes = dt / 60
        let i = days.count - 1
        switch kind {
        case .work:
            health += Rates.workHealth * minutes
            energy += Rates.activeEnergy * minutes
            days[i].work += dt
        case .waste:
            health += Rates.wasteHealth * minutes * (inFocus ? Rates.focusWasteMultiplier : 1)
            energy += Rates.activeEnergy * minutes
            days[i].waste += dt
        case .neutral:
            energy += Rates.activeEnergy * minutes
            days[i].neutral += dt
        case .idle:
            energy += Rates.restEnergy * minutes
        }
        health = min(100, max(0, health))
        energy = min(100, max(0, energy))
        secondsSinceSave += dt
        if secondsSinceSave >= 30 { save() }
    }

    func addHealth(_ amount: Double) {
        health = min(100, max(0, health + amount))
    }

    func save() {
        secondsSinceSave = 0
        let state = SavedState(health: health, energy: energy, lastSaved: Date(), days: days)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: stateURL, options: .atomic)
        }
    }

    /// Loads your work/waste lists, creating the file with defaults the first time.
    func loadLists() -> ActivityLists {
        if let data = try? Data(contentsOf: listsURL) {
            return (try? JSONDecoder().decode(ActivityLists.self, from: data)) ?? .defaults
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(ActivityLists.defaults) {
            try? data.write(to: listsURL, options: .atomic)
        }
        return .defaults
    }

    private func ensureToday() {
        let key = Self.dayKey()
        guard days.last?.date != key else { return }
        if let finished = days.last { onNewDay?(finished) }
        days.append(DayRecord(date: key))
        if days.count > 60 { days.removeFirst(days.count - 60) }
    }

    static func dayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
