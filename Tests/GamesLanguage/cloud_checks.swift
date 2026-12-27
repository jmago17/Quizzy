// Modo `cloud` (2026-12-27): dos aparatos simulados, cada uno con su UserDefaults, y una nube de mentira.

private func check(_ ok: @autoclosure () -> Bool, _ message: String, line: Int = #line) {
    if !ok() { print("FAIL cloud_checks.swift:\(line) \(message)"); exit(1) }
}

private final class FakeCloud: CloudStore {
    var values: [String: Data] = [:]
    func data(forKey key: String) -> Data? { values[key] }
    func put(_ data: Data?, forKey key: String) { values[key] = data }
    var allKeys: [String] { Array(values.keys) }
}

@MainActor private final class Device {
    let suite = "kuizzy-cloud-\(UUID().uuidString)", progress: PuzzleProgress
    var cloud: FakeCloud
    let name: String
    init(_ name: String, _ cloud: FakeCloud) {
        self.name = name; self.cloud = cloud
        progress = PuzzleProgress(defaults: UserDefaults(suiteName: suite)!)
        for (kind, id) in [(PuzzleKind.wordle, "d-day-1"), (.sudoku, "sudoku-1"), (.decoder, DecoderGame.idPrefix + "1")] {
            progress.rememberTodaysPuzzleID(id, kind: kind)
        }
    }
    @discardableResult func sync(decoderOpen: Bool = false) -> [CloudMerger.Change] {
        CloudMerger(progress: progress, cloud: cloud, device: name).sync(decoderOpen: decoderOpen)
    }
    func wipe() { progress.resetLocalProgress(); CloudMerger(progress: progress, cloud: cloud, device: name).wipe() }
    func finish(_ id: String, _ kind: PuzzleKind, _ seconds: Double) { progress.recordTime(seconds, kind: kind, puzzleID: id); progress.markDone(id) }
    deinit { UserDefaults().removePersistentDomain(forName: suite) }
}

@MainActor func cloudChecks() {
    let w = "d-day-1", s = "sudoku-1"
    func pair() -> (FakeCloud, Device, Device) { let c = FakeCloud(); return (c, Device("A", c), Device("B", c)) }

    do { // A medias en A, sigue en B, vuelve a A; y terminado en A no se puede repetir en B.
        let (cloud, a, b) = pair()
        check(a.sync().isEmpty && cloud.values.isEmpty, "sin jugar no se envía nada")
        a.progress.setFound(w, ["CASAS"]); a.progress.setElapsed(w, 40); a.sync()
        let change = b.sync()
        check(change.map(\.kind) == [.wordle] && change[0].oldID == w, "B se entera del cambio")
        check(b.progress.found(w) == ["CASAS"] && b.progress.elapsed(w) == 40, "B sigue donde A lo dejó")
        check(b.sync().isEmpty && a.sync().isEmpty, "sin cambios no hay avisos")
        b.progress.setFound(w, ["CASAS", "PERRO"]); b.finish(w, .wordle, 90); b.sync()
        a.progress.setElapsed(w, 45)   // el reloj de A corría con la partida vieja en pantalla
        check(a.sync().count == 1 && a.progress.isDoneToday(.wordle) && a.progress.completedTime(w) == 90, "A: hecho, con el tiempo de B")
        a.progress.recordTime(5, kind: .wordle, puzzleID: w)
        check(a.progress.completedTime(w) == 90, "A no apunta otro tiempo")
        check(a.progress.best(.wordle) == 90, "el récord viaja")
        // Empezar de nuevo sí viaja.
        a.progress.reset(w); a.sync(); b.sync()
        check(!b.progress.isDone(w) && b.progress.found(w).isEmpty, "empezar de nuevo llega a B")
    }
    do { // Borrar letras en un aparato no se deshace en el otro.
        let (_, a, b) = pair()
        a.progress.setFill(s, ["1": "5", "2": "6"]); a.sync(); b.sync()
        b.progress.setFill(s, ["1": "5"]); b.sync(); a.sync()
        check(a.progress.fill(s) == ["1": "5"], "la corrección llega a A")
    }
    do { // Los dos sin red: gana la más avanzada, en cualquier orden, y los dos acaban igual.
        for flip in [false, true] {
            let (_, a, b) = pair()
            a.progress.setFound(w, ["CASAS"]); b.progress.setFound(w, ["CASAS", "PERRO", "LUNES"])
            let order = flip ? [b, a, b, a] : [a, b, a, b]
            order.forEach { $0.sync() }
            check(a.progress.found(w).count == 3 && b.progress.found(w).count == 3, "gana la avanzada (\(flip))")
            // iCloud se queda con el último envío: si el de A pisa el de B, terminado, B lo repone.
            b.finish(w, .wordle, 80); a.progress.setFound(w, ["CASAS", "PERRO", "LUNES", "MARTE"])
            let before = b.cloud.values
            b.sync(); b.cloud.values = before; a.sync(); b.sync(); a.sync()
            check(a.progress.isDone(w) && b.progress.isDone(w), "lo terminado no se pierde (\(flip))")
        }
    }
    do { // El tablero viaja: B tenía otro crucigrama con el mismo id.
        let (_, a, b) = pair()
        let day = PuzzleSeed.dayIndex(), one = MiniCrosswordGenerator.generate(seed: 1)!, two = MiniCrosswordGenerator.generate(seed: 2)!
        for (d, p) in [(a, one), (b, two)] {
            d.progress.rememberTodaysPuzzleID(p.id, kind: .minicross)
            PuzzleSnapshotStore.save(.crossword(p), kind: .minicross, language: .spanish, day: day, defaults: d.progress.defaults)
        }
        a.progress.setFill(one.id, ["0,1": "A"]); a.sync()
        let change = b.sync()
        check(change.map(\.oldID) == [two.id] && b.progress.todaysPuzzleID(.minicross) == one.id, "B pasa a la partida de A")
        guard case .crossword(let p)? = PuzzleSnapshotStore.load(kind: .minicross, language: .spanish, day: day, defaults: b.progress.defaults) else { return check(false, "sin tablero") }
        check(p.solution == one.solution && b.progress.fill(one.id) == ["0,1": "A"], "mismo tablero y letras")
        // Aparato nuevo, antes de generar nada.
        let c = Device("C", b.cloud); c.sync()
        check(c.progress.todaysPuzzleID(.minicross) == one.id, "aparato nuevo")
    }
    do { // Decoder, Infinito, racha y récords.
        let (_, a, b) = pair()
        let id = DecoderGame.idPrefix + "1"
        DecoderStore(defaults: a.progress.defaults).restore(id: id, guesses: [[0, 1, 2, 3]], hints: [1])
        a.progress.defaults.set(["level": 7, "best": 7, "serial": 9], forKey: DecoderInfiniteStore.key)
        b.progress.defaults.set(["level": 1, "best": 1, "serial": 1], forKey: DecoderInfiniteStore.key)
        a.progress.defaults.set(500, forKey: "arcade.planes.best"); b.progress.defaults.set(700, forKey: "arcade.planes.best")
        a.progress.defaults.set(["2026-01-01"], forKey: "newsraider.puzzleFullDays"); b.progress.defaults.set(["2026-01-02"], forKey: "newsraider.puzzleFullDays")
        a.sync(); b.sync(decoderOpen: true)
        func level(_ d: Device) -> Int? { d.progress.defaults.dictionary(forKey: DecoderInfiniteStore.key)?["level"] as? Int }
        check(level(b) == 1, "con Decoder abierto no se toca"); b.sync(); a.sync()
        check(level(a) == 7 && level(b) == 7, "Infinito: el nivel más alto")
        let store = DecoderStore(defaults: b.progress.defaults)
        check(store.guesses(for: id) == [[0, 1, 2, 3]] && store.revealedHints(for: id) == [1], "Decoder a medias")
        for d in [a, b] {
            check(d.progress.defaults.integer(forKey: "arcade.planes.best") == 700, "récord más alto")
            check(d.progress.defaults.stringArray(forKey: "newsraider.puzzleFullDays") == ["2026-01-01", "2026-01-02"], "racha sumada")
        }
    }
    do { // Borrar en A borra en B, pero no en un aparato que nunca se había sincronizado; y no vuelve solo.
        let (cloud, a, b) = pair()
        a.finish(w, .wordle, 60); a.sync(); b.sync()
        a.wipe(); b.sync(); a.sync(); b.sync()
        check(!a.progress.isDone(w) && !b.progress.isDone(w) && b.progress.best(.wordle) == nil, "borrado en los dos")
        let c = Device("C", cloud); c.finish(s, .sudoku, 70); c.sync(); a.sync()
        check(c.progress.isDone(s) && a.progress.isDone(s), "el aparato nuevo conserva lo suyo")
    }
    do { // Tamaño: iCloud admite 1 MB en total y claves de 64 bytes; y los días viejos se limpian.
        let (cloud, a, _) = pair()
        for kind in PuzzleKind.offered(in: .spanish) {
            let id = a.progress.todaysPuzzleID(kind) ?? "x-\(kind.rawValue)"
            a.progress.rememberTodaysPuzzleID(id, kind: kind)
            a.progress.setFill(id, Dictionary(uniqueKeysWithValues: (0..<144).map { ("\($0 / 12),\($0 % 12)", "A") }))
        }
        PuzzleSnapshotStore.save(.wordSearch(ProceduralPuzzleGenerator.wordSearch(seed: 1, size: .large)!), kind: .wordsearch, language: .spanish, day: PuzzleSeed.dayIndex(), defaults: a.progress.defaults)
        cloud.values["day/2020-01-01/x"] = Data([1])
        a.sync()
        let bytes = cloud.values.values.reduce(0) { $0 + $1.count }
        print("iCloud: \(bytes) bytes por día en \(cloud.values.count) claves")
        check(bytes < 100_000 && cloud.allKeys.allSatisfy { $0.utf8.count <= 64 } && cloud.values["day/2020-01-01/x"] == nil, "tamaño")
    }
    print("PASS iCloud: dos aparatos (continuar, terminar, corregir, sin red, tablero, Decoder, récords, borrar, tamaño)")
}
