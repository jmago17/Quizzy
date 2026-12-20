// Comprobaciones del generador de Sudoku.
var failures = 0, checks = 0
func check(_ ok: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("FAIL [\(line)] \(name)") } else { print("ok   \(name)") }
}

func validSolution(_ p: SudokuPuzzle) -> Bool {
    let geo = SudokuGeometry.of(p.level)
    return geo.units.allSatisfy { Set($0.map { p.solution[$0] }) == Set(1...p.size) }
}

@main struct Runner {
    static func main() {
        let levels: [SudokuLevel] = [.easy, .medium, .hard, .quick, .mini]
        let count = 60
        for level in levels {
            var valid = true, unique = true, subset = true, tierOK = true
            var clues: [Int] = [], tiers: [Int: Int] = [:], worst = 0.0, total = 0.0
            for k in 0..<count {
                let seed = UInt64(1000 + k * 7919)
                let start = DispatchTime.now().uptimeNanoseconds
                let p = SudokuPuzzle.make(seed: seed, level: level)
                let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
                worst = max(worst, ms); total += ms
                let geo = SudokuGeometry.of(level)
                valid = valid && validSolution(p) && p.givens.count == level.size * level.size
                subset = subset && p.givens.indices.allSatisfy { p.givens[$0] == 0 || p.givens[$0] == p.solution[$0] }
                unique = unique && SudokuSolver.countSolutions(p.givens, geo: geo, limit: 2) == 1
                let tier = SudokuSolver.grade(p.givens, geo: geo)
                tierOK = tierOK && tier != nil && tier! <= level.maxTier
                tiers[tier ?? 9, default: 0] += 1
                clues.append(p.clueCount)
            }
            let name = level.rawValue
            check(valid, "\(name): soluciones válidas (\(count) tableros)")
            check(subset, "\(name): las pistas son de la solución")
            check(unique, "\(name): solución única")
            check(tierOK, "\(name): se resuelve sin adivinar con las técnicas de su nivel; niveles \(tiers.sorted { $0.key < $1.key })")
            check(clues.min()! >= level.minClues, "\(name): pistas \(clues.min()!)…\(clues.max()!) (media \(clues.reduce(0, +) / clues.count)), mínimo \(level.minClues)")
            check(worst < 1500, "\(name): genera en \(Int(total / Double(count))) ms de media, \(Int(worst)) ms el peor (Mac, -O)")
            if level == .hard {
                check(Double(tiers.filter { $0.key >= 2 }.values.reduce(0, +)) / Double(count) >= 0.9, "difícil: ≥ 90 % necesita técnicas de medio o más")
            }
        }
        // Medio tiene que tener menos pistas que fácil de media (el nivel se nota).
        let e = (0..<20).map { SudokuPuzzle.make(seed: UInt64(50 + $0), level: .easy).clueCount }.reduce(0, +)
        let m = (0..<20).map { SudokuPuzzle.make(seed: UInt64(50 + $0), level: .medium).clueCount }.reduce(0, +)
        check(m < e, "medio con menos pistas que fácil (\(m / 20) frente a \(e / 20))")

        // Determinismo: misma semilla, mismo tablero e id.
        let a = SudokuPuzzle.make(seed: 424242, level: .hard), b = SudokuPuzzle.make(seed: 424242, level: .hard)
        check(a == b, "misma semilla, mismo tablero")
        check(SudokuPuzzle.make(seed: 424243, level: .hard).givens != a.givens, "otra semilla, otro tablero")
        check(a.id == "sudoku-h424242", "id con nivel y semilla (\(a.id))")
        check(SudokuPuzzle.make(seed: 7, level: .mini, idPrefix: "w-sudoku").id == "w-sudoku-w7", "id del reloj")

        // Nivel del diario: reparte los tres a lo largo de los días (semillas reales: día·131 + 293).
        var spread: [SudokuLevel: Int] = [:]
        for d in 0..<300 { spread[SudokuPuzzle.dailyLevel(seed: UInt64(20_270_000 + d) &* 131 &+ 293), default: 0] += 1 }
        check(spread.count == 3 && spread.values.allSatisfy { $0 > 60 }, "nivel del diario variado: \(spread.map { "\($0.key.rawValue) \($0.value)" }.sorted())")

        // Partida: escribir, notas, guardar y recuperar, resolver.
        let p = SudokuPuzzle.make(seed: 99, level: .quick)
        var board = SudokuBoard(puzzle: p)
        let empty = p.givens.firstIndex(of: 0)!
        let peer = SudokuGeometry.of(p.level).peers[empty].first { p.givens[$0] == 0 }!
        board.toggleNote(p.solution[empty], at: peer, puzzle: p)
        board.toggleNote(2, at: empty, puzzle: p)
        board.set(p.solution[empty], at: empty, puzzle: p)
        check(board.notes[empty] == 0, "al escribir se borran las notas de la casilla")
        check(board.notes[peer] & (1 << p.solution[empty]) == 0, "y esa nota de los vecinos")
        let given = p.givens.firstIndex { $0 != 0 }!
        board.set(9, at: given, puzzle: p)
        check(board.values[given] == p.givens[given], "las pistas no se pueden cambiar")
        board.toggleNote(3, at: peer, puzzle: p)
        let restored = SudokuBoard(puzzle: p, saved: board.saved)
        check(restored == board, "guardar y recuperar")
        check(SudokuBoard(puzzle: p, saved: ["basura"]) == SudokuBoard(puzzle: p), "un guardado roto empieza de cero")
        board.set(p.solution[empty], at: empty, puzzle: p)
        check(board.values[empty] == 0, "tocar el mismo número lo quita")
        check(p.conflicts(p.solution[given], at: peer, in: p.givens) == SudokuGeometry.of(p.level).peers[peer].contains(given), "choques con los vecinos")
        var solve = SudokuBoard(puzzle: p)
        for i in p.givens.indices where p.givens[i] == 0 { solve.set(p.solution[i], at: i, puzzle: p) }
        check(solve.isSolved(p), "rellenar la solución gana")
        // La pista (un único) siempre existe en fácil y su número es el de la solución.
        var hintsOK = true
        for s in 0..<20 {
            let q = SudokuPuzzle.make(seed: UInt64(300 + s), level: .easy)
            if SudokuSolver.nextSingle(q.givens, geo: SudokuGeometry.of(q.level)) == nil { hintsOK = false }
        }
        check(hintsOK, "fácil: siempre hay una casilla deducible para la pista")

        // Rojo = distinto de la solución (2026-12-20): pistas y aciertos nunca; un error aunque no se repita, sí.
        var wrongOK = true, sneaky = 0
        for s in 0..<20 {
            let q = SudokuPuzzle.make(seed: UInt64(500 + s), level: .medium)
            for i in q.givens.indices {
                if q.isWrong(q.solution[i], at: i) || q.isWrong(0, at: i) { wrongOK = false }
                if q.givens[i] == 0 {
                    for v in 1...q.size where v != q.solution[i] {
                        if !q.isWrong(v, at: i) { wrongOK = false }
                        if !q.conflicts(v, at: i, in: q.givens) { sneaky += 1 }
                    }
                } else if q.isWrong((q.givens[i] % q.size) + 1, at: i) { wrongOK = false }
            }
        }
        check(wrongOK && sneaky > 0, "rojo: todo número distinto de la solución (\(sneaky) errores que no se repiten), nunca aciertos ni pistas")

        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
