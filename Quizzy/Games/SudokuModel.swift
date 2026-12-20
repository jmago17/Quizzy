#if os(iOS) || os(watchOS)
//
//  SudokuModel.swift — Kuizzy
//  Sudoku (desde 2026-12-06): reglas, generador y calificador. Foundation pura, compartido con el reloj
//  y probado en `Tests/Sudoku`.
//
//  Formatos: 9×9 (cajas 3×3), 6×6 «Rápido» (cajas 2×3) y 4×4 del reloj (cajas 2×2).
//  Generador: rejilla completa (patrón base barajado con la semilla) → se quitan pistas en orden aleatorio
//  (en 9×9, por parejas simétricas) mientras la solución siga siendo ÚNICA y el puzzle se pueda resolver
//  sin adivinar con las técnicas que permite su nivel. Así el nivel es una medida, no un número de pistas:
//   · Fácil: solo «únicos» (la casilla con un solo número posible, o el número con un solo sitio en su
//     fila/columna/caja). 9×9 con al menos 36 pistas.
//   · Medio: además, candidatos bloqueados (apuntadores y reclamos) y parejas desnudas; o solo únicos con
//     pocas pistas. 9×9 con al menos 28 pistas.
//   · Difícil: además, parejas ocultas, tríos desnudos y X-wing, y tiene que NECESITAR alguna técnica de
//     medio o más (no vale uno de solo únicos).
//  El diario del iPhone es un 9×9 con nivel sacado de la semilla del día (igual para todos).
//

import Foundation

enum SudokuLevel: String, Codable, CaseIterable, Sendable {
    case easy, medium, hard, quick, mini

    var title: String {
        switch self {
        case .easy: return AppLanguage.text("Fácil", "Easy")
        case .medium: return AppLanguage.text("Medio", "Medium")
        case .hard: return AppLanguage.text("Difícil", "Hard")
        case .quick: return AppLanguage.text("Rápido", "Quick")
        case .mini: return "4 × 4"
        }
    }
    /// Lado y forma de la caja de cada formato.
    var size: Int { switch self { case .quick: return 6; case .mini: return 4; default: return 9 } }
    var boxRows: Int { switch self { case .quick, .mini: return 2; default: return 3 } }
    var boxCols: Int { switch self { case .quick: return 3; case .mini: return 2; default: return 3 } }
    /// Técnica más difícil permitida (1 únicos, 2 bloqueados y parejas, 3 ocultas, tríos y X-wing).
    var maxTier: Int { switch self { case .easy, .quick, .mini: return 1; case .medium: return 2; case .hard: return 3 } }
    /// Pistas mínimas (dejan de quitarse al llegar).
    var minClues: Int {
        switch self {
        case .easy: return 36
        case .medium: return 28
        case .hard: return 17
        case .quick: return 12
        case .mini: return 6
        }
    }
}

/// Ids: «sudoku-<letra del nivel><semilla>» (iPhone) y «w-sudoku-w<semilla>» (reloj).
enum SudokuIDs {
    static func tag(_ level: SudokuLevel) -> String {
        switch level { case .easy: return "e"; case .medium: return "m"; case .hard: return "h"; case .quick: return "q"; case .mini: return "w" }
    }
    /// Letra del diario del iPhone (su nivel sale de la semilla).
    static func tag(seed: UInt64) -> String { tag(SudokuPuzzle.dailyLevel(seed: seed)) }
}

struct SudokuPuzzle: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let level: SudokuLevel
    /// Fila a fila; 0 = vacía.
    let givens: [Int]
    let solution: [Int]

    var size: Int { level.size }
    var boxRows: Int { level.boxRows }
    var boxCols: Int { level.boxCols }
    var clueCount: Int { givens.filter { $0 != 0 }.count }

    func box(of i: Int) -> Int {
        let r = i / size, c = i % size
        return (r / boxRows) * (size / boxCols) + c / boxCols
    }
    /// ¿Choca `value` en la casilla `i` con otra casilla de su fila, columna o caja?
    func conflicts(_ value: Int, at i: Int, in grid: [Int]) -> Bool {
        guard value != 0 else { return false }
        return SudokuGeometry.of(level).peers[i].contains { grid[$0] == value }
    }

    /// ¿Está mal el número que ha puesto el jugador en `i`? (Distinto del de la solución; las pistas nunca.)
    /// Desde 2026-12-20 se marca en rojo todo número equivocado, no solo el que se repite (pedido de Josu).
    func isWrong(_ value: Int, at i: Int) -> Bool {
        value != 0 && givens[i] == 0 && value != solution[i]
    }

    // MARK: Generación

    /// El diario del iPhone: 9×9 con un nivel que sale de la semilla (fácil, medio o difícil).
    static func dailyLevel(seed: UInt64) -> SudokuLevel {
        var z = seed &+ 0x5D0C_0DE5
        z = (z ^ (z >> 33)) &* 0xFF51_AFD7_ED55_8CCD
        z ^= z >> 33
        return [.easy, .medium, .hard][Int(z % 3)]
    }

    static func make(seed: UInt64, level: SudokuLevel, idPrefix: String = "sudoku") -> SudokuPuzzle {
        let geo = SudokuGeometry.of(level)
        var rng = SeededGenerator(seed: seed)
        var best: (givens: [Int], solution: [Int], score: Int)?
        // Difícil: hasta 40 intentos (≈ 5 ms cada uno en el Mac) para que pida técnicas de medio o más.
        let attempts = level == .hard ? 40 : 1
        for _ in 0..<attempts {
            let solution = fullGrid(geo, rng: &rng)
            let givens = carve(solution, geo: geo, level: level, rng: &rng)
            let tier = SudokuSolver.grade(givens, geo: geo) ?? 9
            let clues = givens.filter { $0 != 0 }.count
            // Puntuación: cumplir el nivel manda; luego, menos pistas.
            let fits = level != .hard || tier >= 2
            let score = (fits ? 0 : 1000) + clues
            if best == nil || score < best!.score { best = (givens, solution, score) }
            if fits { break }
        }
        let (givens, solution, _) = best!
        return SudokuPuzzle(id: "\(idPrefix)-\(SudokuIDs.tag(level))\(seed)", level: level, givens: givens, solution: solution)
    }

    /// Rejilla completa: patrón base válido barajado (números, filas dentro de su banda, bandas,
    /// columnas dentro de su pila y pilas). Siempre válida por construcción.
    private static func fullGrid(_ geo: SudokuGeometry, rng: inout SeededGenerator) -> [Int] {
        let n = geo.n, br = geo.boxRows, bc = geo.boxCols
        let digits = rng.shuffled(Array(1...n))
        // Bandas: n/br bandas de br filas. Pilas: n/bc pilas de bc columnas.
        let rows = rng.shuffled(Array(0..<(n / br))).flatMap { b in rng.shuffled(Array(0..<br)).map { b * br + $0 } }
        let cols = rng.shuffled(Array(0..<(n / bc))).flatMap { s in rng.shuffled(Array(0..<bc)).map { s * bc + $0 } }
        var grid = [Int](repeating: 0, count: n * n)
        for r in 0..<n {
            for c in 0..<n {
                let rr = rows[r], cc = cols[c]
                grid[r * n + c] = digits[(bc * (rr % br) + rr / br + cc) % n]
            }
        }
        return grid
    }

    private static func carve(_ solution: [Int], geo: SudokuGeometry, level: SudokuLevel, rng: inout SeededGenerator) -> [Int] {
        let n = geo.n
        var givens = solution
        var clues = n * n
        let symmetric = n == 9
        for i in rng.shuffled(Array(0..<(n * n))) {
            guard givens[i] != 0 else { continue }
            let j = n * n - 1 - i
            let pair = symmetric && j != i && givens[j] != 0 ? [i, j] : [i]
            guard clues - pair.count >= level.minClues else { continue }
            var trial = givens
            for k in pair { trial[k] = 0 }
            guard SudokuSolver.countSolutions(trial, geo: geo, limit: 2) == 1,
                  let tier = SudokuSolver.grade(trial, geo: geo), tier <= level.maxTier else { continue }
            givens = trial
            clues -= pair.count
        }
        // Difícil: segunda pasada casilla a casilla (la simetría deja pistas que sobran).
        if level == .hard {
            for i in rng.shuffled(Array(0..<(n * n))) where givens[i] != 0 && clues > level.minClues {
                var trial = givens
                trial[i] = 0
                guard SudokuSolver.countSolutions(trial, geo: geo, limit: 2) == 1,
                      let tier = SudokuSolver.grade(trial, geo: geo), tier <= level.maxTier else { continue }
                givens = trial
                clues -= 1
            }
        }
        return givens
    }
}

/// Casillas de cada fila, columna y caja, y los «vecinos» de cada casilla. Una por formato.
struct SudokuGeometry: Sendable {
    let n: Int, boxRows: Int, boxCols: Int
    let units: [[Int]]          // filas, luego columnas, luego cajas
    let peers: [[Int]]

    private static let cache: [Int: SudokuGeometry] = {
        var all: [Int: SudokuGeometry] = [:]
        for (n, br, bc) in [(9, 3, 3), (6, 2, 3), (4, 2, 2)] { all[n] = SudokuGeometry(n: n, boxRows: br, boxCols: bc) }
        return all
    }()
    static func of(_ level: SudokuLevel) -> SudokuGeometry { cache[level.size]! }

    private init(n: Int, boxRows: Int, boxCols: Int) {
        self.n = n; self.boxRows = boxRows; self.boxCols = boxCols
        var units: [[Int]] = []
        for r in 0..<n { units.append((0..<n).map { r * n + $0 }) }
        for c in 0..<n { units.append((0..<n).map { $0 * n + c }) }
        for br in 0..<(n / boxRows) {
            for bc in 0..<(n / boxCols) {
                var u: [Int] = []
                for r in 0..<boxRows { for c in 0..<boxCols { u.append((br * boxRows + r) * n + bc * boxCols + c) } }
                units.append(u)
            }
        }
        self.units = units
        peers = (0..<(n * n)).map { i in
            Array(Set(units.filter { $0.contains(i) }.flatMap { $0 }).subtracting([i])).sorted()
        }
    }
}

enum SudokuSolver {
    /// Soluciones (hasta `limit`), por vuelta atrás con máscaras de bits.
    static func countSolutions(_ grid: [Int], geo: SudokuGeometry, limit: Int) -> Int {
        var g = grid
        var count = 0
        func candidates(_ i: Int) -> Int {
            var used = 0
            for p in geo.peers[i] where g[p] != 0 { used |= 1 << g[p] }
            return ((1 << (geo.n + 1)) - 2) & ~used
        }
        func search() {
            guard count < limit else { return }
            // Casilla vacía con menos candidatos.
            var bestI = -1, bestMask = 0, bestCount = Int.max
            for i in g.indices where g[i] == 0 {
                let m = candidates(i), k = m.nonzeroBitCount
                if k == 0 { return }
                if k < bestCount { bestI = i; bestMask = m; bestCount = k; if k == 1 { break } }
            }
            guard bestI >= 0 else { count += 1; return }
            var m = bestMask
            while m != 0 {
                let d = m.trailingZeroBitCount
                m &= m - 1
                g[bestI] = d
                search()
                g[bestI] = 0
                if count >= limit { return }
            }
        }
        search()
        return count
    }

    /// Nivel de la técnica más difícil que hace falta para resolverlo sin adivinar (1…3), o nil si ni con
    /// todas sale.
    static func grade(_ grid: [Int], geo: SudokuGeometry) -> Int? {
        var s = LogicState(grid: grid, geo: geo)
        guard s.valid else { return nil }
        var tier = 1
        while !s.solved {
            if s.singles() { continue }
            if s.lockedCandidates() || s.nakedSubsets(size: 2) { tier = max(tier, 2); continue }
            if s.hiddenPairs() || s.nakedSubsets(size: 3) || s.xWing() { tier = max(tier, 3); continue }
            return nil
        }
        return tier
    }

    /// Una casilla que se puede deducir ahora mismo solo con únicos (para la pista). `nil` si no hay.
    static func nextSingle(_ grid: [Int], geo: SudokuGeometry) -> Int? {
        let s = LogicState(grid: grid, geo: geo)
        guard s.valid else { return nil }
        if let i = s.cand.indices.first(where: { s.grid[$0] == 0 && s.cand[$0].nonzeroBitCount == 1 }) { return i }
        for unit in geo.units {
            for d in 1...geo.n {
                let spots = unit.filter { s.grid[$0] == 0 && s.cand[$0] & (1 << d) != 0 }
                if spots.count == 1 { return spots[0] }
            }
        }
        return nil
    }
}

/// Resolución lógica con candidatos.
private struct LogicState {
    let geo: SudokuGeometry
    var grid: [Int]
    var cand: [Int]
    var valid = true

    init(grid: [Int], geo: SudokuGeometry) {
        self.geo = geo
        self.grid = grid
        let all = (1 << (geo.n + 1)) - 2
        cand = grid.map { $0 == 0 ? all : 0 }
        for i in grid.indices where grid[i] != 0 {
            for p in geo.peers[i] {
                if grid[p] == grid[i] { valid = false }
                cand[p] &= ~(1 << grid[i])
            }
        }
        if grid.indices.contains(where: { grid[$0] == 0 && cand[$0] == 0 }) { valid = false }
    }

    var solved: Bool { !grid.contains(0) }

    mutating func place(_ i: Int, _ d: Int) {
        grid[i] = d
        cand[i] = 0
        for p in geo.peers[i] { cand[p] &= ~(1 << d) }
    }

    /// Únicos desnudos y ocultos: coloca todo lo que pueda en una pasada.
    mutating func singles() -> Bool {
        var progress = false
        for i in grid.indices where grid[i] == 0 && cand[i].nonzeroBitCount == 1 {
            place(i, cand[i].trailingZeroBitCount); progress = true
        }
        for unit in geo.units {
            for d in 1...geo.n {
                var spot = -1, count = 0
                for i in unit where grid[i] == 0 && cand[i] & (1 << d) != 0 { spot = i; count += 1 }
                if count == 1 { place(spot, d); progress = true }
            }
        }
        return progress
    }

    /// Quita `d` de las casillas de `cells` que no estén en `keep`. ¿Quitó algo?
    private mutating func eliminate(_ d: Int, from cells: [Int], keep: Set<Int>) -> Bool {
        var changed = false
        for i in cells where !keep.contains(i) && cand[i] & (1 << d) != 0 { cand[i] &= ~(1 << d); changed = true }
        return changed
    }

    /// Apuntadores (caja → fila/columna) y reclamos (fila/columna → caja).
    mutating func lockedCandidates() -> Bool {
        let n = geo.n
        let lines = Array(geo.units[0..<(2 * n)]), boxes = Array(geo.units[(2 * n)...])
        for d in 1...n {
            for box in boxes {
                let spots = box.filter { cand[$0] & (1 << d) != 0 }
                guard spots.count > 1 else { continue }
                for line in lines where spots.allSatisfy(line.contains) {
                    if eliminate(d, from: line, keep: Set(spots)) { return true }
                }
            }
            for line in lines {
                let spots = line.filter { cand[$0] & (1 << d) != 0 }
                guard spots.count > 1 else { continue }
                for box in boxes where spots.allSatisfy(box.contains) {
                    if eliminate(d, from: box, keep: Set(spots)) { return true }
                }
            }
        }
        return false
    }

    /// Parejas (o tríos) desnudas: k casillas de una unidad cuyos candidatos juntos son k números.
    mutating func nakedSubsets(size k: Int) -> Bool {
        for unit in geo.units {
            let open = unit.filter { grid[$0] == 0 && (2...k).contains(cand[$0].nonzeroBitCount) }
            guard open.count >= k else { continue }
            for combo in combinations(open, k) {
                let mask = combo.reduce(0) { $0 | cand[$1] }
                guard mask.nonzeroBitCount == k else { continue }
                var changed = false
                for i in unit where grid[i] == 0 && !combo.contains(i) && cand[i] & mask != 0 { cand[i] &= ~mask; changed = true }
                if changed { return true }
            }
        }
        return false
    }

    /// Parejas ocultas: dos números que en una unidad solo caben en las mismas dos casillas.
    mutating func hiddenPairs() -> Bool {
        for unit in geo.units {
            var where_: [Int: [Int]] = [:]
            for d in 1...geo.n { where_[d] = unit.filter { cand[$0] & (1 << d) != 0 } }
            let twos = where_.filter { $0.value.count == 2 }.keys.sorted()
            for (a, b) in pairs(twos) where where_[a] == where_[b] {
                let mask = (1 << a) | (1 << b)
                var changed = false
                for i in where_[a]! where cand[i] & ~mask != 0 { cand[i] &= mask; changed = true }
                if changed { return true }
            }
        }
        return false
    }

    /// X-wing en filas y en columnas.
    mutating func xWing() -> Bool {
        let n = geo.n
        for d in 1...n {
            for byRows in [true, false] {
                func line(_ k: Int) -> [Int] { (0..<n).map { byRows ? k * n + $0 : $0 * n + k } }
                func across(_ i: Int) -> Int { byRows ? i % n : i / n }
                var two: [(Int, [Int])] = []
                for k in 0..<n {
                    let spots = line(k).filter { cand[$0] & (1 << d) != 0 }
                    if spots.count == 2 { two.append((k, spots.map(across))) }
                }
                for (x, y) in pairs(two.indices.map { $0 }) where two[x].1 == two[y].1 {
                    let keepLines = Set([two[x].0, two[y].0])
                    var changed = false
                    for a in two[x].1 {
                        for k in 0..<n where !keepLines.contains(k) {
                            let i = byRows ? k * n + a : a * n + k
                            if cand[i] & (1 << d) != 0 { cand[i] &= ~(1 << d); changed = true }
                        }
                    }
                    if changed { return true }
                }
            }
        }
        return false
    }

    private func pairs<T>(_ a: [T]) -> [(T, T)] {
        var out: [(T, T)] = []
        for i in a.indices { for j in a.indices where j > i { out.append((a[i], a[j])) } }
        return out
    }
    private func combinations(_ a: [Int], _ k: Int) -> [[Int]] {
        guard k > 0 else { return [[]] }
        guard a.count >= k else { return [] }
        var out: [[Int]] = []
        for (i, x) in a.enumerated() {
            for rest in combinations(Array(a[(i + 1)...]), k - 1) { out.append([x] + rest) }
        }
        return out
    }
}

/// Partida en curso: lo que ha escrito el jugador y sus notas. Se guarda en `PuzzleProgress.found`
/// como `[valores, notas]`: valores = una letra por casilla («0» vacía, «1»…«9»), notas = máscaras separadas
/// por comas (bit d = nota d).
struct SudokuBoard: Equatable, Sendable {
    var values: [Int]
    var notes: [Int]

    init(puzzle: SudokuPuzzle) {
        values = puzzle.givens
        notes = Array(repeating: 0, count: puzzle.givens.count)
    }

    init(puzzle: SudokuPuzzle, saved: [String]) {
        self.init(puzzle: puzzle)
        let n = puzzle.givens.count
        if let v = saved.first, v.count == n {
            for (i, ch) in v.enumerated() where puzzle.givens[i] == 0 { values[i] = Int(String(ch)) ?? 0 }
        }
        if saved.count > 1 {
            let parts = saved[1].split(separator: ",").compactMap { Int($0) }
            if parts.count == n { notes = parts }
        }
    }

    var saved: [String] { [values.map(String.init).joined(), notes.map(String.init).joined(separator: ",")] }

    func isSolved(_ puzzle: SudokuPuzzle) -> Bool { values == puzzle.solution }

    /// Coloca (o quita, si ya estaba) `d` y borra esa nota de los vecinos.
    mutating func set(_ d: Int, at i: Int, puzzle: SudokuPuzzle) {
        guard puzzle.givens[i] == 0 else { return }
        values[i] = values[i] == d ? 0 : d
        if values[i] != 0 {
            notes[i] = 0
            for p in SudokuGeometry.of(puzzle.level).peers[i] { notes[p] &= ~(1 << d) }
        }
    }

    mutating func toggleNote(_ d: Int, at i: Int, puzzle: SudokuPuzzle) {
        guard puzzle.givens[i] == 0, values[i] == 0 else { return }
        notes[i] ^= 1 << d
    }

    mutating func clear(_ i: Int, puzzle: SudokuPuzzle) {
        guard puzzle.givens[i] == 0 else { return }
        values[i] = 0
        notes[i] = 0
    }

    /// Cuántas veces está ya colocado cada número (para apagar el botón cuando están todos).
    func placed(_ d: Int) -> Int { values.filter { $0 == d }.count }
}
#endif
