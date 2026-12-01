
var failures = 0, checks = 0
func check(_ ok: Bool, _ name: String) {
    checks += 1
    if !ok { failures += 1; print("FAIL \(name)") } else { print("ok   \(name)") }
}

/// Juega quitando, en cada paso, una flecha libre al azar (no la de la solución): si alguna vez no
/// queda ninguna libre con flechas en el tablero, el tablero estaría bloqueado.
func greedyClears(_ p: ArrowPuzzle, seed: UInt64) -> Bool {
    var rng = SeededGenerator(seed: seed)
    var run = ArrowsRun(puzzle: p)
    while !run.solved {
        let free = p.arrows.indices.filter { p.isFree($0, removed: run.removed, map: run.map) }
        guard !free.isEmpty else { return false }
        _ = run.tap(free[rng.int(free.count)])
    }
    return run.mistakes == 0
}

@main struct Runner {
    static func main() {
        for (label, rows, cols, maxLen) in [("iPhone 9×12", 12, 9, 8), ("reloj 6×6", 6, 6, 5)] {
            var cover = 0.0, count = 0, minArrows = Int.max, maxArrows = 0, firstFree = 0.0
            var solutionOK = true, greedyOK = true, shapesOK = true, tintsOK = true
            for s in 1...300 {
                let p = ArrowPuzzle.generate(seed: UInt64(s) &* 7919, rows: rows, cols: cols, maxLen: maxLen)
                count += 1
                minArrows = min(minArrows, p.arrows.count); maxArrows = max(maxArrows, p.arrows.count)
                cover += Double(p.arrows.reduce(0) { $0 + $1.cells.count }) / Double(rows * cols)
                // La solución guardada vacía el tablero sin choques.
                var run = ArrowsRun(puzzle: p)
                for i in p.solution { if run.tap(i) != .freed { solutionOK = false } }
                if !run.solved { solutionOK = false }
                // Cualquier orden «codicioso» también (no hay callejones sin salida).
                if !greedyClears(p, seed: UInt64(s)) { greedyOK = false }
                // Formas: casillas vecinas, sin repetir, la punta mira en línea con el cuello.
                let fresh = ArrowsRun(puzzle: p)
                firstFree += Double(p.arrows.indices.filter { p.isFree($0, removed: [], map: fresh.map) }.count) / Double(p.arrows.count)
                for a in p.arrows {
                    if a.cells.count < 2 || Set(a.cells).count != a.cells.count { shapesOK = false }
                    for k in 1..<a.cells.count where abs(a.cells[k].row - a.cells[k - 1].row) + abs(a.cells[k].col - a.cells[k - 1].col) != 1 { shapesOK = false }
                    let neck = a.cells[a.cells.count - 2]
                    if a.head.row - neck.row != a.dir.dr || a.head.col - neck.col != a.dir.dc { shapesOK = false }
                }
                let occ = fresh.map
                for (c, i) in occ {
                    for d in ArrowPuzzle.Dir.allCases {
                        if let j = occ[GridCell(row: c.row + d.dr, col: c.col + d.dc)], j != i, p.arrows[j].tint == p.arrows[i].tint { tintsOK = false }
                    }
                }
            }
            check(solutionOK, "\(label): la solución guardada vacía los 300 tableros")
            check(greedyOK, "\(label): quitar flechas libres en cualquier orden nunca bloquea")
            check(shapesOK, "\(label): formas válidas")
            check(tintsOK, "\(label): flechas que se tocan, de color distinto")
            check(cover / Double(count) > 0.72 && firstFree / Double(count) < 0.5, "\(label): cubre el \(Int(cover / Double(count) * 100)) % del tablero; \(minArrows)…\(maxArrows) flechas; libres al empezar \(Int(firstFree / Double(count) * 100)) %")
        }
        let a = ArrowPuzzle.generate(seed: 42, rows: 12, cols: 9), b = ArrowPuzzle.generate(seed: 42, rows: 12, cols: 9)
        check(a.arrows.map { $0.cells.map { "\($0.row),\($0.col)" } } == b.arrows.map { $0.cells.map { "\($0.row),\($0.col)" } }, "misma semilla, mismo tablero")
        var run = ArrowsRun(puzzle: a)
        _ = run.tap(a.solution[0]); _ = run.tap(a.solution[1])
        if let stuck = a.arrows.indices.first(where: { !a.isFree($0, removed: run.removed, map: run.map) && !run.removed.contains($0) }) { _ = run.tap(stuck) }
        let back = ArrowsRun(puzzle: a, saved: run.saved)
        check(back.removed == run.removed && back.mistakes == run.mistakes && back.mistakes == 1, "guardar y recuperar la partida (\(run.saved))")
        endless()
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}

/// Partida sin fin: cada nivel se puede vaciar, crece y se complica, se guarda y recupera, y 3 choques la acaban.
func endless() {
    for watch in [false, true] {
        let label = watch ? "reloj" : "iPhone"
        var solvable = true, ids = true
        var depthBy: [Int: Double] = [:], freeBy: [Int: Double] = [:], timeBy: [Int: Double] = [:]
        let seeds = 40
        for s in 1...seeds {
            let seed = UInt64(s) &* 104_729
            for level in 1...14 {
                let t0 = Date()
                let p = ArrowsEndless.board(level: level, seed: seed, watch: watch)
                timeBy[level, default: 0] += Date().timeIntervalSince(t0)
                var run = ArrowsRun(puzzle: p)
                for i in p.solution { if run.tap(i) != .freed { solvable = false } }
                if !run.solved || !greedyClears(p, seed: seed &+ UInt64(level)) { solvable = false }
                let want = (watch ? "w-arrows-" : "arrows-") + "\(seed)" + (level == 1 ? "" : "-L\(level)")
                if p.id != want || p.seed != seed { ids = false }
                depthBy[level, default: 0] += Double(p.depth())
                freeBy[level, default: 0] += p.freeAtStart()
            }
        }
        check(solvable, "\(label) sin fin: los niveles 1…14 de \(seeds) partidas se vacían (solución y orden cualquiera)")
        check(ids, "\(label) sin fin: id de la partida en el nivel 1, «-L<n>» en los demás")
        let d = (1...14).map { depthBy[$0]! / Double(seeds) }, f = (1...14).map { freeBy[$0]! / Double(seeds) }
        let summary = (1...14).map { "N\($0): \(String(format: "%.1f", d[$0 - 1])) rondas \(Int(f[$0 - 1] * 100))% libres \(Int(timeBy[$0]! / Double(seeds) * 1000)) ms" }.joined(separator: " · ")
        print("     \(label): \(summary)")
        check(d[13] > d[0] + 1.5 && d[13] >= d[3] && f[13] <= f[0], "\(label) sin fin: los niveles altos piden más rondas (\(String(format: "%.1f", d[0])) → \(String(format: "%.1f", d[13]))) y tienen menos libres")
        let worst = (1...14).map { timeBy[$0]! / Double(seeds) }.max()!
        check(worst < (watch ? 0.25 : 0.4), "\(label) sin fin: generar un nivel tarda \(Int(worst * 1000)) ms como mucho (en el Mac, -O)")
    }
    // Sesión: avanzar, guardar, recuperar, 3 choques.
    var s = ArrowsSession(seed: 77, watch: false)
    for i in s.puzzle.solution { _ = s.tap(i) }
    check(s.run.solved && s.cleared == 1, "sesión: vaciar el nivel 1 cuenta un nivel superado")
    s.advance()
    check(s.level == 2 && s.puzzle.rows == ArrowsEndless.shape(level: 2, watch: false).rows && s.lives == 3, "sesión: pasa al nivel 2, más grande, con las 3 vidas")
    _ = s.tap(s.puzzle.solution[0])
    var crashed = false
    if let stuck = s.puzzle.arrows.indices.first(where: { !s.puzzle.isFree($0, removed: s.run.removed, map: s.run.map) && !s.run.removed.contains($0) }) {
        crashed = s.tap(stuck) != .freed
    }
    let back = ArrowsSession(seed: 77, watch: false, saved: s.saved)
    check(crashed && back.level == 2 && back.crashes == 1 && back.run.removed == s.run.removed && back.lives == 2, "sesión: guardar y recuperar (\(s.saved))")
    let old = ArrowsSession(seed: 77, watch: false, saved: ["3", "x", "5"])
    check(old.level == 1 && old.crashes == 0 && old.run.removed.isEmpty, "sesión: el formato antiguo (sin «L») empieza de cero")
    var dead = ArrowsSession(seed: 91, watch: true)
    var guardRail = 0
    while !dead.over, guardRail < 50 {
        guardRail += 1
        if let stuck = dead.puzzle.arrows.indices.first(where: { !dead.puzzle.isFree($0, removed: dead.run.removed, map: dead.run.map) && !dead.run.removed.contains($0) }) {
            _ = dead.tap(stuck)
        } else if let free = dead.run.freeArrow() { _ = dead.tap(free); if dead.run.solved { dead.advance() } }
    }
    check(dead.over && dead.crashes == 3 && dead.tap(dead.puzzle.arrows.indices.first!) == .none, "sesión: con 3 choques se acaba y no admite más toques")
    check(ArrowsSession.level(fromSaved: ["L7", "c2", "1"]) == 7 && ArrowsSession.level(fromSaved: ["3"]) == nil, "sesión: nivel guardado legible sin generar")
}
