#if os(iOS) || os(watchOS)
import Foundation

struct DailyKey: Hashable, Sendable {
    let day: Int
    let language: PuzzleLanguage

    init(date: Date = .now, language: PuzzleLanguage = AppLanguage.current) {
        day = PuzzleSeed.dayIndex(date: date)
        self.language = language
    }
}

/// Freeze generated word grids, rather than reconstructing them over saved fills.
/// This is additive: the historical progress dictionary and Spanish IDs are untouched.
enum PuzzleSnapshotStore {
    private static let key = "newsraider.puzzleSnapshots.v1"
    enum Grid: Codable, Sendable {
        case quartiles(QuartilePuzzle)
        case wordSearch(WordSearchPuzzle)
        case crossword(CrosswordPuzzle)
        case anygram(AnygramPuzzle)
    }

    static func slot(kind: PuzzleKind, language: PuzzleLanguage, day: Int) -> String {
        "\(day)|\(language.rawValue)|\(kind.rawValue)"
    }

    static func load(kind: PuzzleKind, language: PuzzleLanguage, day: Int,
                     defaults: UserDefaults) -> Grid? {
        let data = (defaults.dictionary(forKey: key) as? [String: Data])?[slot(kind: kind, language: language, day: day)]
        return data.flatMap { try? JSONDecoder().decode(Grid.self, from: $0) }
    }

    private static let lock = NSLock()

    static func clear(defaults: UserDefaults) {
        lock.withLock { defaults.removeObject(forKey: key) }
    }

    /// The first grid committed wins, even if prefetch finished during generation.
    @discardableResult
    static func save(_ grid: Grid, kind: PuzzleKind, language: PuzzleLanguage, day: Int,
                     defaults: UserDefaults) -> Grid {
        guard let data = try? JSONEncoder().encode(grid) else { return grid }
        lock.lock()
        defer { lock.unlock() }
        let id = slot(kind: kind, language: language, day: day)
        var records = defaults.dictionary(forKey: key) as? [String: Data] ?? [:]
        if let saved = records[id], let existing = try? JSONDecoder().decode(Grid.self, from: saved) {
            return existing
        }
        records[id] = data
        // Keep recent daily grids. This never deletes historical fills or timings.
        records = records.filter { record in
            guard let prefix = record.key.split(separator: "|").first,
                  let storedDay = Int(prefix) else { return false }
            return storedDay >= day - 30
        }
        defaults.set(records, forKey: key)
        return grid
    }
}
#endif
