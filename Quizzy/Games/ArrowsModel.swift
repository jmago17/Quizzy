#if os(iOS) || os(watchOS)
//
//  ArrowsModel.swift — Flechazo sin UI (compartido por iPhone y Watch). Desde 2026-11-30.
//
//  Tablero con flechas en forma de línea con codos. Tocar una flecha la lanza hacia donde apunta su
//  punta: si todas las casillas desde la punta hasta el borde están libres, sale entera (el cuerpo
//  sigue a la punta); si no, choca con la primera que se cruza y vuelve a su sitio. Hay que vaciar
//  el tablero. Mecánica del género «arrow escape»; nombre y dibujo propios.
//
//  Generación con solución garantizada: se colocan las flechas de una en una y cada una solo puede
//  apuntar a un camino que, en ese momento, está libre hasta el borde. Sacarlas en el orden inverso
//  al de colocación siempre funciona (al sacar la n-ésima ya no queda ninguna de las colocadas
//  después, y el tablero es el de cuando se colocó).
//

import Foundation

struct ArrowPuzzle: Identifiable, Sendable {
    enum Dir: Int, CaseIterable, Sendable {
        case up, right, down, left
        var dr: Int { [-1, 0, 1, 0][rawValue] }
        var dc: Int { [0, 1, 0, -1][rawValue] }
    }
    struct Arrow: Sendable {
        /// De la cola a la punta; cada casilla es vecina de la anterior.
        let cells: [GridCell]
        let dir: Dir
        /// Índice de color, distinto del de las flechas que se tocan.
        let tint: Int
        var head: GridCell { cells[cells.count - 1] }
    }

    let id: String
    /// Semilla con la que se generó (la partida sin fin saca de ella los niveles siguientes).
    let seed: UInt64
    let rows: Int, cols: Int
    let arrows: [Arrow]
    /// Orden de colocación invertido: una solución (se usa para la pista y los tests).
    let solution: [Int]

    static let tints = 8

    func inside(_ c: GridCell) -> Bool { (0..<rows).contains(c.row) && (0..<cols).contains(c.col) }

    /// Casillas desde la punta (sin incluirla) hasta el borde, en orden.
    func ray(_ i: Int) -> [GridCell] {
        let a = arrows[i]
        var out: [GridCell] = []
        var c = GridCell(row: a.head.row + a.dir.dr, col: a.head.col + a.dir.dc)
        while inside(c) { out.append(c); c = GridCell(row: c.row + a.dir.dr, col: c.col + a.dir.dc) }
        return out
    }

    /// Qué flecha ocupa cada casilla.
    func occupancy() -> [GridCell: Int] {
        var map: [GridCell: Int] = [:]
        for (i, a) in arrows.enumerated() { for c in a.cells { map[c] = i } }
        return map
    }

    /// La primera flecha (aún en el tablero) que se cruza en el camino de `i`, y cuántas casillas
    /// libres hay antes de ella. `nil` = sale.
    func blocker(of i: Int, removed: Set<Int>, map: [GridCell: Int]) -> (arrow: Int, free: Int)? {
        for (k, c) in ray(i).enumerated() {
            if let j = map[c], j != i, !removed.contains(j) { return (j, k) }
        }
        return nil
    }

    func isFree(_ i: Int, removed: Set<Int>, map: [GridCell: Int]) -> Bool {
        !removed.contains(i) && blocker(of: i, removed: removed, map: map) == nil
    }

    /// Rondas para vaciar el tablero sacando a la vez todas las libres en cada ronda. Cuantas más,
    /// más cadenas de «esta tapa a esa» hay que leer: es la medida de dificultad de la partida sin fin.
    func depth() -> Int {
        let map = occupancy()
        var removed = Set<Int>(), rounds = 0
        while removed.count < arrows.count {
            let free = arrows.indices.filter { isFree($0, removed: removed, map: map) }
            guard !free.isEmpty else { return Int.max }
            removed.formUnion(free)
            rounds += 1
        }
        return rounds
    }

    /// Parte de las flechas que salen a la primera.
    func freeAtStart() -> Double {
        guard !arrows.isEmpty else { return 0 }
        let map = occupancy()
        return Double(arrows.indices.filter { isFree($0, removed: [], map: map) }.count) / Double(arrows.count)
    }

    /// `rows`×`cols`, flechas de 2…`maxLen` casillas. `fill` = parte del tablero que se intenta cubrir.
    /// `edge` (0…1) = cuánto se evita que la punta quede cerca del borde mirando fuera (más = más difícil).
    static func generate(seed: UInt64, rows: Int, cols: Int, maxLen: Int = 5, fill: Double = 0.93, edge: Double = 0,
                         idPrefix: String = "arrows-", idSuffix: String = "") -> ArrowPuzzle {
        var rng = SeededGenerator(seed: seed)
        var owner = Array(repeating: Array(repeating: -1, count: cols), count: rows)
        var placed: [(cells: [GridCell], dir: Dir)] = []
        let target = Int(Double(rows * cols) * fill)
        var covered = 0
        func inside(_ c: GridCell) -> Bool { (0..<rows).contains(c.row) && (0..<cols).contains(c.col) }
        func empty(_ c: GridCell) -> Bool { inside(c) && owner[c.row][c.col] < 0 }

        var misses = 0
        while covered < target, misses < rows * cols * 30 {
            let empties = (0..<rows).flatMap { r in (0..<cols).map { GridCell(row: r, col: $0) } }.filter(empty)
            guard !empties.isEmpty else { break }
            let head = empties[rng.int(empties.count)]
            var made: (cells: [GridCell], dir: Dir)?
            // Primero el camino más largo hasta el borde: cuantas más casillas tenga, más flechas
            // posteriores lo taparán y menos saldrán a la primera (si no, el tablero es un paseo).
            func reach(_ d: Dir) -> Int {
                var n = 0, c = GridCell(row: head.row + d.dr, col: head.col + d.dc)
                while inside(c) { n += 1; c = GridCell(row: c.row + d.dr, col: c.col + d.dc) }
                return n
            }
            let dirs = rng.shuffled(Dir.allCases).sorted { reach($0) + rng.int(3) > reach($1) }
            for dir in dirs {
                // Punta pegada al borde mirando fuera = sale a la primera y no tiene gracia: casi nunca.
                // `edge` endurece esto en los niveles altos (y evita también la punta a dos del borde).
                let r = reach(dir)
                if r == 0, rng.int(100) < 80 + Int(18 * edge) { continue }
                if r == 1, rng.int(100) < 50 + Int(40 * edge) { continue }
                if r == 2, edge > 0, rng.int(100) < Int(50 * edge) { continue }
                // Camino libre hasta el borde.
                var ray: Set<GridCell> = []
                var c = GridCell(row: head.row + dir.dr, col: head.col + dir.dc)
                var clear = true
                while inside(c) {
                    if !empty(c) { clear = false; break }
                    ray.insert(c); c = GridCell(row: c.row + dir.dr, col: c.col + dir.dc)
                }
                guard clear else { continue }
                // La casilla de detrás de la punta, en línea con ella (la punta mira por donde sale).
                let neck = GridCell(row: head.row - dir.dr, col: head.col - dir.dc)
                guard empty(neck) else { continue }
                var body = [head, neck]
                let want = 2 + rng.int(maxLen - 1)
                var straight = 0
                while body.count < want {
                    let last = body[body.count - 1], prev = body[body.count - 2]
                    let forward = GridCell(row: 2 * last.row - prev.row, col: 2 * last.col - prev.col)
                    var options = Dir.allCases.map { GridCell(row: last.row + $0.dr, col: last.col + $0.dc) }
                        .filter { empty($0) && !ray.contains($0) && !body.contains($0) }
                    guard !options.isEmpty else { break }
                    // Codos a menudo, pero no siempre: líneas con forma, no garabatos.
                    if options.contains(forward), straight < 1 || rng.int(3) == 0 { options = [forward] }
                    let next = options[rng.int(options.count)]
                    straight = next == forward ? straight + 1 : 0
                    body.append(next)
                }
                made = (Array(body.reversed()), dir)
                break
            }
            guard let arrow = made else { misses += 1; continue }
            misses = 0
            for c in arrow.cells { owner[c.row][c.col] = placed.count }
            placed.append(arrow)
            covered += arrow.cells.count
        }

        // Colores: uno que no use ninguna flecha vecina (8 en la paleta; una flecha larga puede tocar a 6 o 7).
        var tints = Array(repeating: -1, count: placed.count)
        for i in placed.indices {
            var used = Set<Int>()
            for c in placed[i].cells {
                for d in Dir.allCases {
                    let n = GridCell(row: c.row + d.dr, col: c.col + d.dc)
                    if inside(n), owner[n.row][n.col] >= 0, owner[n.row][n.col] != i, tints[owner[n.row][n.col]] >= 0 { used.insert(tints[owner[n.row][n.col]]) }
                }
            }
            let start = rng.int(tints.count == 0 ? 1 : Self.tints)
            tints[i] = (0..<Self.tints).map { ($0 + start) % Self.tints }.first { !used.contains($0) } ?? start
        }
        let arrows = placed.enumerated().map { Arrow(cells: $0.element.cells, dir: $0.element.dir, tint: tints[$0.offset]) }
        return ArrowPuzzle(id: idPrefix + "\(seed)" + idSuffix, seed: seed, rows: rows, cols: cols, arrows: arrows,
                           solution: Array(arrows.indices.reversed()))
    }
}

/// Partida sin fin (desde 2026-12-01, pedido de Josu: «más complejo, e infinito, hasta que el usuario haga 3
/// fallos»). Niveles cada vez más grandes y enrevesados, todos sacados de la semilla de la partida (el diario es
/// el mismo para todos); 3 choques en total y se acaba. Puntuación = niveles superados.
enum ArrowsEndless {
    static let lives = 3

    /// Tamaño del nivel `level` (desde 1). iPhone: de 5×6 a 10×13; reloj: de 4×4 a 6×6 (más no se puede tocar).
    static func shape(level: Int, watch: Bool) -> (rows: Int, cols: Int, maxLen: Int) {
        let l = max(1, level)
        if watch {
            let steps: [(Int, Int, Int)] = [(4, 4, 3), (5, 5, 4), (5, 5, 4), (6, 6, 5)]
            return steps[min(l, steps.count) - 1]
        }
        let steps: [(Int, Int, Int)] = [(6, 5, 4), (7, 6, 5), (8, 6, 5), (9, 7, 6), (10, 7, 6), (11, 8, 7), (12, 9, 8), (12, 9, 8), (13, 10, 8)]
        return steps[min(l, steps.count) - 1]
    }

    /// Cuánto se evita el borde (0…1): sube con el nivel y llega al máximo en el 12.
    static func edge(level: Int) -> Double { min(1, Double(max(0, level - 1)) / 11) }

    /// De cuántos tableros candidatos se elige el más enrevesado (más rondas, menos libres al empezar).
    static func candidates(level: Int, watch: Bool) -> Int { min(watch ? 6 : 5, 1 + max(0, level - 1) / 2) }

    /// El tablero del nivel `level` de la partida con semilla `seed`. El nivel 1 lleva el id de la partida
    /// (`arrows-<seed>`, el que guarda el progreso); los siguientes, `-L<n>`.
    static func board(level: Int, seed: UInt64, watch: Bool) -> ArrowPuzzle {
        let (rows, cols, maxLen) = shape(level: level, watch: watch)
        let prefix = watch ? "w-arrows-" : "arrows-"
        var best: ArrowPuzzle?
        var bestScore = (Int.min, Double.infinity)
        for k in 0..<candidates(level: level, watch: watch) {
            // Semilla propia de cada nivel y candidato; el id sigue siendo el de la partida.
            let s = level == 1 && k == 0 ? seed : seed &+ UInt64(level) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(k) &* 0xBF58_476D_1CE4_E5B9
            let p = ArrowPuzzle.generate(seed: s, rows: rows, cols: cols, maxLen: maxLen, edge: edge(level: level), idPrefix: prefix)
            let score = (p.depth(), p.freeAtStart())
            if score.0 > bestScore.0 || (score.0 == bestScore.0 && score.1 < bestScore.1) { best = p; bestScore = score }
        }
        let p = best!
        return ArrowPuzzle(id: prefix + "\(seed)" + (level == 1 ? "" : "-L\(level)"), seed: seed, rows: p.rows, cols: p.cols,
                           arrows: p.arrows, solution: p.solution)
    }
}

/// Estado de una partida sin fin. Se guarda en `PuzzleProgress.found` del id de la partida como
/// `["L<nivel>", "c<choques>", índices de las flechas que han salido en este nivel…]`.
struct ArrowsSession: Sendable {
    let seed: UInt64
    let watch: Bool
    private(set) var level: Int
    private(set) var crashes: Int
    private(set) var run: ArrowsRun

    init(seed: UInt64, watch: Bool, saved: [String] = []) {
        self.seed = seed
        self.watch = watch
        let lvl = saved.first { $0.hasPrefix("L") }.flatMap { Int($0.dropFirst()) } ?? 1
        level = max(1, lvl)
        crashes = min(ArrowsEndless.lives, saved.first { $0.hasPrefix("c") }.flatMap { Int($0.dropFirst()) } ?? 0)
        // Partidas guardadas con el formato de antes (un solo tablero, sin «L»): se empieza de cero.
        let current = saved.first?.hasPrefix("L") == true ? saved.filter { Int($0) != nil } : []
        run = ArrowsRun(puzzle: ArrowsEndless.board(level: level, seed: seed, watch: watch), saved: current)
    }

    /// Nivel guardado, sin generar el tablero (para el subtítulo del hub).
    static func level(fromSaved saved: [String]) -> Int? {
        saved.first { $0.hasPrefix("L") }.flatMap { Int($0.dropFirst()) }
    }

    var saved: [String] { ["L\(level)", "c\(crashes)"] + run.order.map(String.init) }
    var lives: Int { max(0, ArrowsEndless.lives - crashes) }
    var over: Bool { lives == 0 }
    /// Niveles superados (la puntuación).
    var cleared: Int { run.solved ? level : level - 1 }
    var puzzle: ArrowPuzzle { run.puzzle }

    mutating func tap(_ i: Int) -> ArrowsRun.Outcome {
        guard !over, !run.solved else { return .none }
        let out = run.tap(i)
        if case .blocked = out { crashes += 1 }
        return out
    }

    /// Tras vaciar el tablero: el nivel siguiente.
    mutating func advance() {
        guard run.solved, !over else { return }
        level += 1
        run = ArrowsRun(puzzle: ArrowsEndless.board(level: level, seed: seed, watch: watch))
    }

    #if DEBUG
    /// Para capturas: saltar a un nivel.
    mutating func debugJump(to n: Int) {
        level = max(1, n)
        run = ArrowsRun(puzzle: ArrowsEndless.board(level: level, seed: seed, watch: watch))
    }
    mutating func debugFree(_ i: Int) { _ = run.tap(i) }
    #endif
}

/// Partida en curso, sin UI: qué flechas han salido y cuántos choques. Se guarda como lista de
/// textos en `PuzzleProgress.found` (índices de las que han salido, en orden, y «x» por choque).
struct ArrowsRun: Sendable {
    let puzzle: ArrowPuzzle
    let map: [GridCell: Int]
    private(set) var removed: Set<Int> = []
    private(set) var order: [Int] = []
    private(set) var mistakes = 0

    init(puzzle: ArrowPuzzle, saved: [String] = []) {
        self.puzzle = puzzle
        map = puzzle.occupancy()
        for s in saved {
            if s == "x" { mistakes += 1 }
            else if let i = Int(s), puzzle.arrows.indices.contains(i), !removed.contains(i) { removed.insert(i); order.append(i) }
        }
    }

    var saved: [String] { order.map(String.init) + Array(repeating: "x", count: mistakes) }
    var left: Int { puzzle.arrows.count - removed.count }
    var solved: Bool { left == 0 }

    enum Outcome: Equatable { case freed, blocked(by: Int, free: Int), none }

    mutating func tap(_ i: Int) -> Outcome {
        guard puzzle.arrows.indices.contains(i), !removed.contains(i) else { return .none }
        if let b = puzzle.blocker(of: i, removed: removed, map: map) {
            mistakes += 1
            return .blocked(by: b.arrow, free: b.free)
        }
        removed.insert(i); order.append(i)
        return .freed
    }

    /// Una flecha que sale ya (para la pista). Prefiere la que toca en la solución.
    func freeArrow() -> Int? {
        puzzle.solution.first { puzzle.isFree($0, removed: removed, map: map) }
            ?? puzzle.arrows.indices.first { puzzle.isFree($0, removed: removed, map: map) }
    }

    /// Flecha bajo un punto del tablero (en casillas). Si la casilla está vacía, la más cercana a
    /// menos de 0,75 casillas: en la muñeca el dedo tapa la casilla.
    func arrow(atRow y: Double, col x: Double) -> Int? {
        let cell = GridCell(row: Int(y.rounded(.down)), col: Int(x.rounded(.down)))
        if let i = map[cell], !removed.contains(i) { return i }
        var best: (Int, Double)?
        for (c, i) in map where !removed.contains(i) {
            let d = hypot(Double(c.row) + 0.5 - y, Double(c.col) + 0.5 - x)
            if d < 0.75, d < (best?.1 ?? .infinity) { best = (i, d) }
        }
        return best?.0
    }
}
#endif
