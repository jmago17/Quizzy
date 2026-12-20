#if os(iOS) || os(watchOS)
//
//  FleetModel.swift — Flotilla (2026-12-20, sustituye a Hashtag).
//
//  Hundir la flota de deducción, de diseño propio (idea de Josu: tablero pequeño, 5 rondas, islas).
//  Reglas: tablero 7×7 con islas; flota de 4 barcos (3, 2, 2 y 1 casillas) en línea recta, que no se tocan ni
//  en diagonal y no pisan islas. En el borde se ve cuántas casillas de barco hay en cada fila y columna.
//  5 rondas de hasta 3 disparos; tras cada ronda, agua / tocado / hundido. Se gana tocando todas las casillas
//  de barco. Sin UI: lo usa `FleetGame` y lo prueba `Tests/Fleet`.
//
//  El generador exige que las pistas NO basten para fijar la flota (3…16 flotas posibles: disparar sirve) y
//  que un jugador automático voraz (`FleetSolver.autoplay`) la hunda en ≤ 4 rondas (queda una de margen).
//

import Foundation

struct FleetPuzzle: Identifiable, Sendable, Hashable {
    static let size = 7
    static let lengths = [3, 2, 2, 1]
    static let rounds = 5
    static let shotsPerRound = 3

    let id: String
    let islands: Set<Int>
    /// Casillas de cada barco, en el orden de `lengths`.
    let ships: [[Int]]
    let rowCounts: [Int]
    let colCounts: [Int]

    var shipCells: Set<Int> { Set(ships.flatMap { $0 }) }
    func ship(at cell: Int) -> Int? { ships.firstIndex { $0.contains(cell) } }

    static func row(_ i: Int) -> Int { i / size }
    static func col(_ i: Int) -> Int { i % size }

    /// Vecinas en las 8 direcciones (sin la propia).
    static func neighbours(_ i: Int) -> [Int] {
        var out: [Int] = []
        for dr in -1...1 { for dc in -1...1 where dr != 0 || dc != 0 {
            let r = row(i) + dr, c = col(i) + dc
            if (0..<size).contains(r), (0..<size).contains(c) { out.append(r * size + c) }
        } }
        return out
    }

    static func counts(of cells: Set<Int>) -> (rows: [Int], cols: [Int]) {
        var rows = [Int](repeating: 0, count: size), cols = rows
        for i in cells { rows[row(i)] += 1; cols[col(i)] += 1 }
        return (rows, cols)
    }
}

/// Resultado de un disparo.
enum FleetOutcome: Equatable, Sendable { case water, hit, sunk(Int) }

/// Estado de una partida: las rondas disparadas. Se guarda en `PuzzleProgress.found` como "12,13,20" por ronda.
struct FleetSession: Sendable, Equatable {
    let puzzle: FleetPuzzle
    private(set) var rounds: [[Int]] = []

    init(puzzle: FleetPuzzle, saved: [String] = []) {
        self.puzzle = puzzle
        for line in saved.prefix(FleetPuzzle.rounds) {
            let shots = line.split(separator: ",").compactMap { Int($0) }
                .filter { (0..<(FleetPuzzle.size * FleetPuzzle.size)).contains($0) }
            if !shots.isEmpty { rounds.append(shots) }
        }
    }

    var encoded: [String] { rounds.map { $0.map(String.init).joined(separator: ",") } }
    var shots: Set<Int> { Set(rounds.flatMap { $0 }) }
    var hits: Set<Int> { shots.intersection(puzzle.shipCells) }
    var misses: Set<Int> { shots.subtracting(puzzle.shipCells) }
    var roundsLeft: Int { FleetPuzzle.rounds - rounds.count }

    func isSunk(_ ship: Int) -> Bool { puzzle.ships[ship].allSatisfy(shots.contains) }
    var sunkCount: Int { puzzle.ships.indices.filter(isSunk).count }
    var won: Bool { puzzle.shipCells.isSubset(of: shots) }
    var lost: Bool { !won && roundsLeft <= 0 }
    var over: Bool { won || lost }

    /// Agua sabida: fallos y, alrededor de cada barco hundido, sus vecinas (los barcos no se tocan).
    var knownWater: Set<Int> {
        var water = misses
        for s in puzzle.ships.indices where isSunk(s) {
            for c in puzzle.ships[s] { for n in FleetPuzzle.neighbours(c) where !puzzle.shipCells.contains(n) { water.insert(n) } }
        }
        return water.subtracting(puzzle.islands)
    }

    func outcome(of cell: Int) -> FleetOutcome? {
        guard shots.contains(cell) else { return nil }
        guard let s = puzzle.ship(at: cell) else { return .water }
        return isSunk(s) ? .sunk(s) : .hit
    }

    /// Dispara una ronda (1…3 casillas nuevas, sin islas). Devuelve false si no vale.
    @discardableResult
    mutating func fire(_ targets: [Int]) -> Bool {
        let fresh = targets.filter { !shots.contains($0) && !puzzle.islands.contains($0) }
        guard !over, !fresh.isEmpty, fresh.count <= FleetPuzzle.shotsPerRound, Set(fresh).count == fresh.count else { return false }
        rounds.append(fresh)
        return true
    }
}

enum FleetSolver {
    /// Todas las colocaciones de un barco de `length` casillas (en máscara de 49 bits).
    struct Placement { let cells: [Int]; let mask: UInt64; let halo: UInt64 }

    static func placements(length: Int, blocked: UInt64) -> [Placement] {
        let n = FleetPuzzle.size
        var out: [Placement] = []
        let dirs: [(Int, Int)] = length == 1 ? [(0, 1)] : [(0, 1), (1, 0)]
        for r in 0..<n { for c in 0..<n { for (dr, dc) in dirs {
            let er = r + dr * (length - 1), ec = c + dc * (length - 1)
            guard er < n, ec < n else { continue }
            let cells = (0..<length).map { (r + dr * $0) * n + (c + dc * $0) }
            var mask: UInt64 = 0, halo: UInt64 = 0
            for i in cells {
                mask |= 1 << UInt64(i); halo |= 1 << UInt64(i)
                for nb in FleetPuzzle.neighbours(i) { halo |= 1 << UInt64(nb) }
            }
            guard mask & blocked == 0 else { continue }
            out.append(Placement(cells: cells, mask: mask, halo: halo))
        } } }
        return out
    }

    static func mask(_ cells: Set<Int>) -> UInt64 { cells.reduce(0) { $0 | (1 << UInt64($1)) } }

    /// Flotas (como conjuntos de casillas, sin repetir) compatibles con las pistas, lo sabido y las islas.
    /// `limit` corta la búsqueda: con eso basta para saber «una / pocas / muchas».
    static func solutions(islands: Set<Int>, rowCounts: [Int], colCounts: [Int],
                          hits: Set<Int> = [], water: Set<Int> = [], limit: Int = 64) -> [Set<Int>] {
        let n = FleetPuzzle.size
        let blocked = mask(islands) | mask(water)
        let hitMask = mask(hits)
        let lengths = FleetPuzzle.lengths
        let options = lengths.map { placements(length: $0, blocked: blocked) }
        var found = Set<UInt64>()
        var rows = [Int](repeating: 0, count: n), cols = rows

        func fits(_ p: Placement) -> Bool {
            var r = rows, c = cols
            for i in p.cells {
                r[i / n] += 1; c[i % n] += 1
                if r[i / n] > rowCounts[i / n] || c[i % n] > colCounts[i % n] { return false }
            }
            return true
        }
        func place(_ k: Int, from start: Int, used: UInt64, halo: UInt64) {
            if found.count >= limit { return }
            if k == lengths.count {
                guard rows == rowCounts, cols == colCounts, hitMask & ~used == 0 else { return }
                found.insert(used); return
            }
            // Barcos iguales seguidos (los dos de 2): el segundo empieza después del primero, sin duplicar.
            let begin = k > 0 && lengths[k] == lengths[k - 1] ? start : 0
            for j in begin..<options[k].count {
                let p = options[k][j]
                guard p.mask & halo == 0, fits(p) else { continue }
                for i in p.cells { rows[i / n] += 1; cols[i % n] += 1 }
                place(k + 1, from: j + 1, used: used | p.mask, halo: halo | p.halo)
                for i in p.cells { rows[i / n] -= 1; cols[i % n] -= 1 }
                if found.count >= limit { return }
            }
        }
        place(0, from: 0, used: 0, halo: 0)
        return found.map { m in Set((0..<(n * n)).filter { m & (1 << UInt64($0)) != 0 }) }
    }

    /// Jugador automático voraz: cada ronda dispara a las casillas que más flotas posibles tienen como barco.
    /// Devuelve las rondas que necesita (o `rounds + 1` si no acaba). Sirve para medir y para el generador.
    static func autoplay(_ puzzle: FleetPuzzle, maxRounds: Int = FleetPuzzle.rounds) -> Int {
        var session = FleetSession(puzzle: puzzle)
        var round = 0
        while !session.won && round < maxRounds {
            let water = session.knownWater
            let sols = solutions(islands: puzzle.islands, rowCounts: puzzle.rowCounts, colCounts: puzzle.colCounts,
                                 hits: session.hits, water: water, limit: 256)
            guard !sols.isEmpty else { return maxRounds + 1 }   // no debería pasar: la flota real siempre cabe
            var freq = [Int](repeating: 0, count: FleetPuzzle.size * FleetPuzzle.size)
            for s in sols { for i in s { freq[i] += 1 } }
            let candidates = (0..<freq.count).filter { freq[$0] > 0 && !session.shots.contains($0) }
                .sorted { freq[$0] != freq[$1] ? freq[$0] > freq[$1] : $0 < $1 }
            session.fire(Array(candidates.prefix(FleetPuzzle.shotsPerRound)))
            round += 1
        }
        return session.won ? round : maxRounds + 1
    }
}

enum FleetGenerator {
    /// Partida de la semilla. Intenta tableros hasta cumplir: 3…16 flotas posibles con las pistas y el jugador
    /// automático hunde la flota en ≤ 4 rondas. Si no lo logra (no ha pasado al medir), devuelve el último válido.
    static func generate(seed: UInt64) -> FleetPuzzle {
        var rng = SeededGenerator(seed: seed)
        var last: FleetPuzzle?
        for _ in 0..<400 {
            guard let p = candidate(&rng, id: "fleet-\(seed)") else { continue }
            last = p
            let n = FleetSolver.solutions(islands: p.islands, rowCounts: p.rowCounts, colCounts: p.colCounts, limit: 17).count
            guard (3...16).contains(n) else { continue }
            guard FleetSolver.autoplay(p) <= 4 else { continue }
            return p
        }
        return last!
    }

    private static func candidate(_ rng: inout SeededGenerator, id: String) -> FleetPuzzle? {
        let n = FleetPuzzle.size
        // Islas: 2 a 4, de 1 o 2 casillas.
        var islands = Set<Int>()
        for _ in 0..<(2 + rng.int(3)) {
            let i = rng.int(n * n)
            islands.insert(i)
            if rng.int(2) == 0 {
                let options = [i - n, i + n, i % n > 0 ? i - 1 : -1, i % n < n - 1 ? i + 1 : -1].filter { (0..<(n * n)).contains($0) }
                islands.insert(options[rng.int(options.count)])
            }
        }
        var ships: [[Int]] = []
        var halo: UInt64 = 0
        let blocked = FleetSolver.mask(islands)
        for length in FleetPuzzle.lengths {
            let options = FleetSolver.placements(length: length, blocked: blocked).filter { $0.mask & halo == 0 }
            guard !options.isEmpty else { return nil }
            let p = options[rng.int(options.count)]
            ships.append(p.cells); halo |= p.halo
        }
        let counts = FleetPuzzle.counts(of: Set(ships.flatMap { $0 }))
        return FleetPuzzle(id: id, islands: islands, ships: ships, rowCounts: counts.rows, colCounts: counts.cols)
    }
}
#endif
