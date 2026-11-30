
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
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
