#if os(iOS)
//
//  CloudSync.swift — el progreso entre el iPhone y el iPad, por iCloud (2026-12-27)
//
//  Los juegos de hoy (con su tablero), Decoder Infinito, la racha, los tiempos y los récords viajan por el almacén
//  clave-valor de iCloud de la persona: sin registro y sin servidor nuestro. El progreso sigue viviendo en
//  `PuzzleProgress.defaults`; esto solo lo compara con la nube y lo funde.
//
//  Cada registro lleva un vector de versiones (aparato → número de envíos). Si el de la nube desciende del último que
//  vimos, manda; si los dos aparatos jugaron por separado, gana la partida más avanzada. No se comparan relojes.
//

import Foundation

/// Lo que se usa de `NSUbiquitousKeyValueStore`; en los tests, un diccionario.
protocol CloudStore: AnyObject {
    func data(forKey key: String) -> Data?
    func put(_ data: Data?, forKey key: String)
    var allKeys: [String] { get }
}

/// Un registro de la nube: contenido más vector de versiones.
struct CloudRecord {
    var body: [String: Any]
    var versions: [String: Int] = [:]

    init(body: [String: Any]) { self.body = body }
    init?(_ data: Data?) {
        guard let data, let all = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              let body = all["body"] as? [String: Any] else { return nil }
        self.body = body
        versions = all["versions"] as? [String: Int] ?? [:]
    }
    var data: Data? {
        try? PropertyListSerialization.data(fromPropertyList: ["body": body, "versions": versions], format: .binary, options: 0)
    }
    /// Contiene todo lo que había en `other`.
    func includes(_ other: CloudRecord) -> Bool { other.versions.allSatisfy { versions[$0.key, default: 0] >= $0.value } }
}

@MainActor
struct CloudMerger {
    /// Un diario que ha cambiado por lo que venía de otro aparato.
    struct Change { let kind: PuzzleKind, oldID: String? }

    let progress: PuzzleProgress
    let cloud: CloudStore
    let device: String
    private var defaults: UserDefaults { progress.defaults }

    private static let baseKey = "cloud.base.v1", wipeKey = "cloud.wipe"
    static let infiniteKey = "infinite", totalsKey = "totals", cloudWipeKey = "wipe"
    static let recordKeys = ["arcade.planes.best", "arcade.aliens.best", "arcade.leaks.best", "arcade.echo.best", "arrows.endless.best"]
    private static let timingsKey = "newsraider.puzzleTimings"
    private static let fullDaysKeys = ["newsraider.puzzleFullDays", "en|newsraider.puzzleFullDays"]
    private static let puzzlesKey = "newsraider.puzzles", idsKey = "newsraider.dailyPuzzleIDs"
    private static let snapshotsKey = "newsraider.puzzleSnapshots.v1"

    // MARK: Entrada

    /// Funde lo de aquí y lo de la nube. `decoderOpen`: con Decoder en pantalla no se toca el Infinito (al cerrarse lo reescribe).
    func sync(decoderOpen: Bool = false) -> [Change] {
        applyRemoteWipe()
        prune()
        let changes = PuzzleKind.offered(in: AppLanguage.puzzles).compactMap(syncDaily)
        if !decoderOpen { syncInfinite() }
        syncTotals()
        if !changes.isEmpty { progress.noteDayIfComplete(); progress.objectWillChange.send() }
        return changes
    }

    /// «Borrar progreso»: también en la nube y, por la marca, en los demás aparatos.
    func wipe() {
        for key in cloud.allKeys { cloud.put(nil, forKey: key) }
        let mark = UUID().uuidString
        cloud.put(Data(mark.utf8), forKey: Self.cloudWipeKey)
        defaults.set(mark, forKey: Self.wipeKey)
        forgetBase()
    }

    /// Otra cuenta de iCloud: lo último sincronizado ya no vale como referencia.
    func forgetBase() { defaults.removeObject(forKey: Self.baseKey) }

    private func applyRemoteWipe() {
        guard let data = cloud.data(forKey: Self.cloudWipeKey) else { return }
        let mark = String(decoding: data, as: UTF8.self)
        guard mark != defaults.string(forKey: Self.wipeKey) else { return }
        defaults.set(mark, forKey: Self.wipeKey)
        // Un aparato que nunca se había sincronizado conserva lo suyo: el borrado no iba por él.
        guard !base.isEmpty else { return }
        progress.resetLocalProgress()
        forgetBase()
    }

    // MARK: Referencia (lo último sincronizado)

    private var base: [String: Data] { defaults.dictionary(forKey: Self.baseKey) as? [String: Data] ?? [:] }
    private func setBase(_ record: CloudRecord, _ key: String) {
        var all = base
        all[key] = record.data
        defaults.set(all, forKey: Self.baseKey)
    }

    /// Solo se guardan hoy y los dos días anteriores.
    private func prune() {
        let calendar = Calendar(identifier: .gregorian)
        let limit = calendar.date(byAdding: .day, value: -2, to: PuzzleSeed.effectiveDate())!
        let c = calendar.dateComponents([.year, .month, .day], from: limit)
        let oldest = String(format: "day/%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        for key in cloud.allKeys where key.hasPrefix("day/") && key < oldest { cloud.put(nil, forKey: key) }
        let old = base
        let kept = old.filter { !$0.key.hasPrefix("day/") || $0.key >= oldest }
        if kept.count != old.count { defaults.set(kept, forKey: Self.baseKey) }
    }

    private enum Verdict { case push, adopt, nothing }

    /// `content`: lo que cuenta como cambio (sin el reloj). `score`: cuánto lleva; decide cuando los dos jugaron por separado.
    private func verdict(local: [String: Any], key: String, remote: CloudRecord?, isFresh: ([String: Any]) -> Bool,
                         content: ([String: Any]) -> NSDictionary, score: ([String: Any]) -> [Int]) -> Verdict {
        let base = CloudRecord(self.base[key])
        guard let remote else { return isFresh(local) ? .nothing : .push }
        let same = content(local) == content(remote.body)
        let localChanged = base.map { content(local) != content($0.body) } ?? !isFresh(local)
        if same {
            // Mismo tablero: el reloj que más lleve.
            if let base, remote.includes(base), base.includes(remote), !score(remote.body).lexicographicallyPrecedes(score(local)) { return .nothing }
            return score(remote.body).lexicographicallyPrecedes(score(local)) ? .push : .adopt
        }
        if let base {
            if base.includes(remote) { return .push }                          // la nube no trae nada nuevo
            if remote.includes(base), !localChanged { return .adopt }          // sigue donde se dejó
        } else if !localChanged { return .adopt }
        return score(local).lexicographicallyPrecedes(score(remote.body)) ? .adopt : .push
    }

    private func push(_ body: [String: Any], key: String, remote: CloudRecord?) {
        var record = CloudRecord(body: body)
        record.versions = (CloudRecord(base[key])?.versions ?? [:]).merging(remote?.versions ?? [:], uniquingKeysWith: max)
        record.versions[device, default: 0] += 1
        cloud.put(record.data, forKey: key)
        setBase(record, key)
    }

    // MARK: Un diario

    func dailyKey(_ kind: PuzzleKind) -> String {
        "day/\(progress.todayKey)/" + PuzzleProgress.languageKey(kind.rawValue, language: AppLanguage.puzzles, kind: kind)
    }

    private func syncDaily(_ kind: PuzzleKind) -> Change? {
        let key = dailyKey(kind)
        let snapshot = PuzzleSnapshotStore.slot(kind: kind, language: AppLanguage.puzzles, day: PuzzleSeed.dayIndex())
        let local = localDaily(kind, snapshot: snapshot)
        let localID = local["id"] as? String
        let remote = CloudRecord(cloud.data(forKey: key))
        // Otra partida que aquí no se puede reconstruir (otra versión de la app): se deja en paz.
        if let remote, remote.body["grid"] == nil, remote.body["id"] as? String != localID { return nil }
        switch verdict(local: local, key: key, remote: remote, isFresh: Self.isFresh, content: Self.content, score: Self.score) {
        case .nothing: return nil
        case .push:
            guard localID != nil else { return nil }
            push(local, key: key, remote: remote)
            return nil
        case .adopt:
            guard let remote else { return nil }
            if let grid = remote.body["grid"] as? Data,
               (try? JSONDecoder().decode(PuzzleSnapshotStore.Grid.self, from: grid)) == nil { return nil }
            let changed = Self.content(local) != Self.content(remote.body) || local["grid"] as? Data != remote.body["grid"] as? Data
            write(remote.body, kind: kind, snapshot: snapshot)
            setBase(remote, key)
            return changed ? Change(kind: kind, oldID: localID) : nil
        }
    }

    private func localDaily(_ kind: PuzzleKind, snapshot: String) -> [String: Any] {
        guard let id = progress.todaysPuzzleID(kind) else { return [:] }
        var body: [String: Any] = ["id": id]
        body["entry"] = (defaults.dictionary(forKey: Self.puzzlesKey) ?? [:])[id]
        body["time"] = progress.completedTime(id)
        body["grid"] = (defaults.dictionary(forKey: Self.snapshotsKey) as? [String: Data])?[snapshot]
        // El Anygram incluido en la app no se guarda como tablero del día, pero el otro aparato puede tener uno propio.
        if kind == .anygram, body["grid"] == nil, let included = AnygramDefault.puzzle, included.id == id {
            body["grid"] = try? JSONEncoder().encode(PuzzleSnapshotStore.Grid.anygram(included))
        }
        if kind == .decoder {
            let store = DecoderStore(defaults: defaults)
            let guesses = store.guesses(for: id), hints = store.revealedHints(for: id)
            if !guesses.isEmpty { body["guesses"] = guesses }
            if !hints.isEmpty { body["hints"] = hints }
        }
        return body
    }

    private func write(_ body: [String: Any], kind: PuzzleKind, snapshot: String) {
        guard let id = body["id"] as? String else { return }
        if let grid = body["grid"] as? Data {
            var all = defaults.dictionary(forKey: Self.snapshotsKey) as? [String: Data] ?? [:]
            all[snapshot] = grid
            defaults.set(all, forKey: Self.snapshotsKey)
        }
        progress.rememberTodaysPuzzleID(id, kind: kind)
        var puzzles = defaults.dictionary(forKey: Self.puzzlesKey) ?? [:]
        puzzles[id] = body["entry"]
        defaults.set(puzzles, forKey: Self.puzzlesKey)
        // Ya se terminó en otro aparato: aquí no vuelve a contar tiempo ni va a Game Center.
        if let time = body["time"] as? Double, progress.completedTime(id) == nil {
            var timings = defaults.dictionary(forKey: Self.timingsKey) as? [String: [Double]] ?? [:]
            timings["completed:\(id)"] = [time]
            defaults.set(timings, forKey: Self.timingsKey)
        }
        if kind == .decoder {
            let store = DecoderStore(defaults: defaults)
            store.clear(id: id)
            store.restore(id: id, guesses: body["guesses"] as? [[Int]] ?? [], hints: body["hints"] as? [Int] ?? [])
        }
    }

    private static func filled(_ body: [String: Any]) -> Int {
        let entry = body["entry"] as? [String: Any] ?? [:]
        return (entry["found"] as? [String] ?? []).filter { !$0.isEmpty }.count
            + (entry["fill"] as? [String: String] ?? [:]).values.filter { !$0.isEmpty }.count
            + (body["guesses"] as? [[Int]] ?? []).count
    }
    private static func isDone(_ body: [String: Any]) -> Bool { (body["entry"] as? [String: Any])?["done"] as? Bool ?? false }
    private static func isFresh(_ body: [String: Any]) -> Bool {
        filled(body) == 0 && !isDone(body) && body["hints"] == nil && (body["entry"] as? [String: Any])?["hints"] == nil
    }
    private static func score(_ body: [String: Any]) -> [Int] {
        [isDone(body) ? 1 : 0, filled(body), (body["entry"] as? [String: Any])?["elapsed"] as? Int ?? 0]
    }
    private static func content(_ body: [String: Any]) -> NSDictionary {
        var entry = body["entry"] as? [String: Any] ?? [:]
        for key in ["elapsed", "tileOrder"] { entry.removeValue(forKey: key) }
        if (entry["found"] as? [String])?.isEmpty == true { entry.removeValue(forKey: "found") }
        if (entry["fill"] as? [String: String])?.isEmpty == true { entry.removeValue(forKey: "fill") }
        var rest = body
        for key in ["grid", "time"] { rest.removeValue(forKey: key) }
        rest["entry"] = entry
        return rest as NSDictionary
    }

    // MARK: Decoder Infinito

    private func syncInfinite() {
        let store = DecoderInfiniteStore.key
        let local = defaults.dictionary(forKey: store) ?? [:]
        let remote = CloudRecord(cloud.data(forKey: Self.infiniteKey))
        func number(_ body: [String: Any], _ key: String) -> Int { body[key] as? Int ?? 0 }
        let verdict = verdict(local: local, key: Self.infiniteKey, remote: remote, isFresh: { $0.isEmpty }, content: {
            $0.filter { !["elapsed", "wheel", "selected", "draft"].contains($0.key) } as NSDictionary
        }, score: { [number($0, "best"), number($0, "level"), number($0, "serial"), ($0["guesses"] as? [[Int]])?.count ?? 0, number($0, "elapsed")] })
        switch verdict {
        case .nothing: break
        case .push: push(local, key: Self.infiniteKey, remote: remote)
        case .adopt:
            guard let remote else { return }
            defaults.set(remote.body, forKey: store)
            setBase(remote, Self.infiniteKey)
        }
    }

    // MARK: Racha, tiempos y récords (se suman; nunca bajan)

    private func syncTotals() {
        let remote = CloudRecord(cloud.data(forKey: Self.totalsKey))
        let theirs = remote?.body ?? [:], before = CloudRecord(base[Self.totalsKey])?.body ?? [:]
        var merged: [String: Any] = [:]
        for key in Self.recordKeys {
            let best = max(defaults.integer(forKey: key), theirs[key] as? Int ?? 0)
            if best > 0 { merged[key] = best }
            if best > defaults.integer(forKey: key) { defaults.set(best, forKey: key) }
        }
        for key in Self.fullDaysKeys {
            let mine = defaults.stringArray(forKey: key) ?? []
            let days = Array(Set(mine).union(theirs[key] as? [String] ?? []).sorted().suffix(400))
            if !days.isEmpty { merged[key] = days }
            if Set(days) != Set(mine) { defaults.set(days, forKey: key) }
        }
        let stored = defaults.dictionary(forKey: Self.timingsKey) as? [String: [Double]] ?? [:]
        let mine = stored.filter { !$0.key.hasPrefix("completed:") }
        let other = theirs["timings"] as? [String: [Double]] ?? [:], old = before["timings"] as? [String: [Double]] ?? [:]
        var timings: [String: [Double]] = [:]
        for key in Set(mine.keys).union(other.keys) {
            let a = mine[key] ?? [], b = other[key] ?? []
            var samples = b.isEmpty || b == old[key] ? a : a == old[key] || a.count < b.count ? b : a
            // El mejor tiempo es el récord: no se pierde al quedarse con la otra lista.
            if let best = (a + b).min(), let kept = samples.min(), best < kept { samples = [best] + samples.suffix(29) }
            timings[key] = samples
        }
        if timings != mine { defaults.set(stored.merging(timings, uniquingKeysWith: { _, new in new }), forKey: Self.timingsKey) }
        if !timings.isEmpty { merged["timings"] = timings }
        guard !merged.isEmpty else { return }
        if merged as NSDictionary != theirs as NSDictionary { push(merged, key: Self.totalsKey, remote: remote) }
        else if let remote { setBase(remote, Self.totalsKey) }
    }
}
#endif
