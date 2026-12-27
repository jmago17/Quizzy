#if os(iOS)
//
//  MiniCrossword.swift — News Raider
//  Interlocked mini crossword. Unlike the sparse criss-cross the classic
//  generator produces (words touching at a single letter, ~25% of letters
//  checked), every cell here belongs to at least one entry and most belong to
//  two, so solving one word genuinely helps with its neighbours.
//

import Foundation

enum MiniCrosswordGenerator {

    // MARK: Shapes

    /// A grid shape: rows × cols plus the blocked cells.
    ///
    /// Both the sizes and the block placements were measured rather than
    /// guessed. A fully dense grid (every letter in an across *and* a down
    /// word) is unsolvable at this bank size: the odds of a random column
    /// spelling a word are ~0.03%, and a 5×5 needs five of them at once, so
    /// the search exhausts its tree in ~6k steps. Blocked cells break that
    /// deadlock; each shape below was verified to solve on 10/10 seeds with
    /// 10 distinct grids, no orphan cells and no filler clues.
    struct Shape {
        let rows: Int
        let cols: Int
        let blocks: [GridCell]
        /// Percentage of playable cells that belong to both an across and a
        /// down word. Larger grids need more blocks, so this drops with size.
        let interlock: Int

        static func make(_ rows: Int, _ cols: Int, _ pairs: [(Int, Int)], _ interlock: Int) -> Shape {
            Shape(rows: rows, cols: cols,
                  blocks: pairs.map { GridCell(row: $0.0, col: $0.1) },
                  interlock: interlock)
        }
    }

    /// Shapes grouped by day of week, so the puzzle changes shape and length
    /// through the week: quick grids on weekdays, the bigger ones at the
    /// weekend when there is more time to sit with them.
    static let shapesByWeekday: [[Shape]] = [
        // 0 · Sunday — biggest
        [.make(7, 7, [(0,3),(1,1),(1,3),(2,1),(3,2),(3,4),(4,5),(5,3),(5,5),(6,3)], 67),
         .make(7, 7, [(0,5),(1,3),(1,5),(3,1),(3,2),(3,4),(3,5),(5,1),(5,3),(6,1)], 67)],
        // 1 · Monday — smallest, most interlocked
        [.make(5, 5, [(0,0),(1,0),(1,1),(3,3),(3,4),(4,4)], 89),
         .make(5, 5, [(0,0),(1,1),(3,3),(4,4)], 81),
         .make(5, 5, [(0,0),(1,3),(3,1),(4,4)], 81)],
        // 2 · Tuesday
        [.make(5, 5, [(1,3),(1,4),(3,0),(3,1)], 81),
         .make(5, 5, [(0,1),(0,2),(0,4),(4,0),(4,2),(4,3)], 79),
         .make(5, 5, [(0,0),(0,2),(0,3),(4,1),(4,2),(4,4)], 79)],
        // 3 · Wednesday
        [.make(6, 5, [(0,4),(1,0),(1,1),(4,3),(4,4),(5,0)], 83),
         .make(6, 5, [(0,1),(2,4),(3,0),(5,3)], 77),
         .make(6, 5, [(1,4),(2,1),(3,3),(4,0)], 69)],
        // 4 · Thursday
        [.make(7, 5, [(0,0),(0,1),(1,0),(1,1),(3,1),(3,3),(5,3),(5,4),(6,3),(6,4)], 80),
         .make(7, 5, [(1,4),(2,3),(4,1),(5,0)], 74),
         .make(7, 5, [(0,3),(1,0),(2,3),(4,1),(5,4),(6,1)], 72)],
        // 5 · Friday
        [.make(6, 6, [(0,3),(0,4),(1,0),(4,5),(5,1),(5,2)], 87),
         .make(6, 6, [(0,1),(0,5),(1,2),(4,3),(5,0),(5,4)], 73),
         .make(6, 6, [(0,0),(0,5),(1,0),(2,2),(3,3),(4,5),(5,0),(5,5)], 71)],
        // 6 · Saturday
        [.make(7, 6, [(0,0),(0,4),(0,5),(1,4),(2,3),(4,2),(5,1),(6,0),(6,1),(6,5)], 69),
         .make(7, 6, [(1,5),(2,1),(2,2),(4,3),(4,4),(5,0)], 67),
         .make(6, 6, [(0,3),(0,4),(1,0),(4,5),(5,1),(5,2)], 87)]
    ]

    /// Rejilla grande (9×9, 24–28 palabras de 3 a 7 letras): el crucigrama de TODOS los días y de «Jugar otro».
    /// Formas simétricas, conexas y sin casillas huérfanas, buscadas al azar (2026-12-27) para tener POCOS
    /// huecos de 3 letras: de 2 a 6 por rejilla. Las anteriores tenían unos 13 al día para un banco de 118
    /// palabras de 3 letras, y por eso ARO, ERA o ECO salían cada tres días.
    static let bigShapes: [Shape] = [
        .make(9, 9, [(0,1),(0,3),(1,5),(1,6),(1,7),(2,3),(3,0),(3,6),(3,7),(4,4),(5,1),(5,2),(5,8),(6,5),(7,1),(7,2),(7,3),(8,5),(8,7)], 67),
        .make(9, 9, [(0,4),(1,1),(1,6),(1,7),(2,4),(3,6),(3,8),(4,3),(4,5),(5,0),(5,2),(6,4),(7,1),(7,2),(7,7),(8,4)], 73),
        .make(9, 9, [(0,4),(1,1),(1,6),(1,8),(2,4),(3,6),(3,8),(4,3),(4,5),(5,0),(5,2),(6,4),(7,0),(7,2),(7,7),(8,4)], 70),
        .make(9, 9, [(0,4),(1,1),(1,8),(2,4),(3,1),(3,6),(3,8),(4,3),(4,5),(5,0),(5,2),(5,7),(6,4),(7,0),(7,7),(8,4)], 73),
        .make(9, 9, [(0,4),(1,1),(1,3),(1,7),(2,4),(3,3),(4,0),(4,2),(4,6),(4,8),(5,5),(6,4),(7,1),(7,5),(7,7),(8,4)], 72),
        .make(9, 9, [(0,1),(0,3),(1,5),(1,7),(2,3),(3,4),(4,0),(4,2),(4,6),(4,8),(5,4),(6,5),(7,1),(7,3),(8,5),(8,7)], 73),
        .make(9, 9, [(0,4),(1,0),(1,5),(1,7),(2,4),(3,0),(3,7),(4,0),(4,2),(4,6),(4,8),(5,1),(5,8),(6,4),(7,1),(7,3),(7,8),(8,4)], 68),
        .make(9, 9, [(0,5),(0,7),(1,1),(2,5),(3,1),(3,2),(3,4),(4,0),(4,8),(5,4),(5,6),(5,7),(6,3),(7,7),(8,1),(8,3)], 73)
    ]

    /// Día de la semana de `dayIndex` con 0 = domingo. `dayIndex` 0 es el 1 de enero de 2026, que fue
    /// JUEVES: hasta el 2026-12-16 se usaba `dayIndex % 7` y las formas iban desfasadas 4 días
    /// (el 7×7 «del domingo» salía los jueves).
    static func weekday(dayIndex: Int) -> Int { (((dayIndex + 4) % 7) + 7) % 7 }

    private struct Slot {
        let cells: [GridCell]
        let across: Bool
        var length: Int { cells.count }
    }

    // MARK: Entry points

    /// Días que descansa una palabra del diario antes de poder volver a salir (y tamaño del bloque de `avoided`).
    static let restDays = 8

    /// El diario. La forma y la semilla salen de la fecha, y ninguna palabra se repite en `restDays` días.
    /// Todo depende solo de `dayIndex`: el tablero es el mismo para todos (Game Center compara tiempos).
    static func daily(dayIndex: Int) -> CrosswordPuzzle? {
        if let ready = dailyCache.puzzle(dayIndex) { return ready }
        // Red de seguridad: si ninguna forma grande se llenara, el mini del día de la semana.
        let seed = UInt64(abs(dayIndex)) &* 131 &+ 251
        guard let puzzle = pick(avoiding: neighbours(of: dayIndex).map { daily(dayIndex: $0)?.entries.map(\.word) ?? [] },
                                small: shapesByWeekday[weekday(dayIndex: dayIndex)],
                                seed: seed, id: "minicross-d\(dayIndex)") else { return nil }
        dailyCache.store(puzzle, day: dayIndex)
        return puzzle
    }

    /// Días cuyas palabras no puede usar `dayIndex`, del más cercano al más lejano. Mirar siempre «los 8
    /// anteriores» obligaría a calcular la cadena entera desde el primer día. En su lugar, bloques de 8 días:
    /// los pares solo miran su propio bloque; los impares, el suyo y los dos pares vecinos (24 tableros como mucho).
    static func neighbours(of dayIndex: Int) -> [Int] {
        let position = ((dayIndex % restDays) + restDays) % restDays
        let start = dayIndex - position
        let isEven = (start / restDays) % 2 == 0
        let days = isEven ? Array(start..<dayIndex)
            : Array((dayIndex - restDays)..<dayIndex) + Array((start + restDays)...(dayIndex + restDays))
        return days.sorted { (abs($0 - dayIndex), $0) < (abs($1 - dayIndex), $1) }
    }

    /// «Jugar otro»: evita las palabras de `recent` (crucigramas ya vistos en este aparato, el último primero).
    static func generate(seed: UInt64, avoiding recent: [[String]] = []) -> CrosswordPuzzle? {
        pick(avoiding: recent, small: shapesByWeekday.flatMap { $0 }, seed: seed, id: "minicross-\(seed)")
    }

    /// Prueba las formas grandes sin ninguna palabra de `avoiding`; si no sale, va soltando los más lejanos.
    private static func pick(avoiding: [[String]], small: [Shape], seed: UInt64, id: String) -> CrosswordPuzzle? {
        var rng = SeededGenerator(seed: seed)
        let shapes = rng.shuffled(bigShapes)
        var kept = avoiding.count
        while true {
            let banned = Set(avoiding.prefix(kept).joined().map(family))
            for _ in 0..<3 {
                for shape in shapes {
                    if let puzzle = build(shape: shape, seed: rng.next(), id: id, banned: banned, budget: 1_500) { return puzzle }
                }
            }
            if kept == 0 { break }
            kept = kept * 3 / 4
        }
        for shape in rng.shuffled(small) {
            if let puzzle = build(shape: shape, seed: rng.next(), id: id, banned: [], budget: 150_000) { return puzzle }
        }
        return nil
    }

    /// ECO y ECOS, FLOR y FLORES cuentan como la misma palabra.
    static func family(_ word: String) -> String {
        for ending in ["S", "ES"] where word.hasSuffix(ending) {
            let stem = String(word.dropLast(ending.count))
            if bank.clueText[stem] != nil { return stem }
        }
        return word
    }

    /// Los diarios ya calculados en este proceso (cada uno necesita a sus vecinos).
    private final class DailyCache: @unchecked Sendable {
        private let lock = NSLock()
        private var puzzles: [Int: CrosswordPuzzle] = [:]
        func puzzle(_ day: Int) -> CrosswordPuzzle? { lock.withLock { puzzles[day] } }
        func store(_ puzzle: CrosswordPuzzle, day: Int) {
            lock.withLock {
                puzzles = puzzles.filter { abs($0.key - day) <= 4 * restDays }
                puzzles[day] = puzzle
            }
        }
    }
    private static let dailyCache = DailyCache()

    // MARK: Construction

    /// Palabra lista para la búsqueda: letras como bytes (Ñ = 91) y familia (`family`) como número.
    private struct Candidate: Sendable {
        let word: String
        let letters: [UInt8]
        let family: String
    }

    /// Only words that carry a real clue are eligible: "Palabra de N letras" is not a clue.
    /// Sorted, because a Dictionary has no stable order *between runs* and the same seed must
    /// always give the same grid (saved letters are matched against it).
    private static let bank: (clueText: [String: String], byLength: [Int: [String]]) = {
        let clues = PuzzleLexicon.clues.filter { $0.word.allSatisfy(\.isLetter) }
        let text = Dictionary(clues.map { ($0.word, $0.clue) }, uniquingKeysWith: { a, _ in a })
        return (text, Dictionary(grouping: text.keys.sorted(), by: \.count))
    }()
    private static let candidates: [Int: [Candidate]] = bank.byLength.mapValues { words in
        words.map { word in
            Candidate(word: word, letters: word.unicodeScalars.map { $0 == "Ñ" ? 91 : UInt8(truncatingIfNeeded: $0.value) },
                      family: family(word))
        }
    }

    private static func build(shape: Shape, seed: UInt64, id: String, banned: Set<String>, budget: Int) -> CrosswordPuzzle? {
        let slots = makeSlots(shape: shape)
        guard slots.count >= 6 else { return nil }

        var rng = SeededGenerator(seed: seed)
        var pools: [[Candidate]] = Array(repeating: [], count: 10)
        for length in Set(slots.map(\.length)).sorted() {   // un Set no tiene orden estable entre ejecuciones
            pools[length] = rng.shuffled((candidates[length] ?? []).filter { !banned.contains($0.family) })
            guard pools[length].count >= 3 else { return nil }
        }

        var letters = [UInt8](repeating: 0, count: shape.rows * shape.cols)
        var used = Set<String>(), steps = 0
        let open = slots.map { $0.cells.map { $0.row * shape.cols + $0.col } }
        guard fill(slots: open, pools: pools, letters: &letters,
                   used: &used, steps: &steps, budget: budget) else { return nil }

        func letter(_ cell: GridCell) -> String {
            let byte = letters[cell.row * shape.cols + cell.col]
            return byte == 91 ? "Ñ" : String(UnicodeScalar(byte))
        }
        let entries: [CrossEntry] = slots.compactMap { slot in
            let word = slot.cells.map(letter).joined()
            guard let clue = bank.clueText[word], let first = slot.cells.first else { return nil }
            return CrossEntry(word: word, clue: clue, dir: slot.across ? "H" : "V",
                              row: first.row, col: first.col, len: word.count)
        }
        // Every slot must have produced a clued entry; a partial grid would
        // leave the player staring at a word with no definition.
        guard entries.count == slots.count else { return nil }

        let solution = Dictionary(slots.flatMap(\.cells).map { ($0.key, letter($0)) }, uniquingKeysWith: { a, _ in a })
        return CrosswordPuzzle(id: id,
                               size: max(shape.rows, shape.cols),
                               rows: shape.rows,
                               cols: shape.cols,
                               blocks: shape.blocks.map { [$0.row, $0.col] },
                               solution: solution,
                               entries: entries.sorted {
                                   ($0.row, $0.col, $0.dir) < ($1.row, $1.col, $1.dir)
                               },
                               full: true)
    }

    private static func makeSlots(shape: Shape) -> [Slot] {
        let blocked = Set(shape.blocks)
        var slots: [Slot] = []
        for row in 0..<shape.rows {
            var run: [GridCell] = []
            for col in 0...shape.cols {
                let cell = GridCell(row: row, col: col)
                if col < shape.cols, !blocked.contains(cell) { run.append(cell) }
                else {
                    if run.count >= 3 { slots.append(Slot(cells: run, across: true)) }
                    run = []
                }
            }
        }
        for col in 0..<shape.cols {
            var run: [GridCell] = []
            for row in 0...shape.rows {
                let cell = GridCell(row: row, col: col)
                if row < shape.rows, !blocked.contains(cell) { run.append(cell) }
                else {
                    if run.count >= 3 { slots.append(Slot(cells: run, across: false)) }
                    run = []
                }
            }
        }
        return slots
    }

    /// Backtracking search, always expanding the most constrained slot first.
    /// An interlocked grid is a constraint problem, not incremental placement:
    /// a greedy fill strands itself almost immediately.
    private static func fill(slots: [[Int]],
                             pools: [[Candidate]],
                             letters: inout [UInt8],
                             used: inout Set<String>,
                             steps: inout Int,
                             budget: Int) -> Bool {
        if slots.isEmpty { return true }
        steps += 1
        if steps > budget { return false }

        var bestIndex = 0
        var best: [Candidate] = []
        var bestCount = Int.max
        for (index, slot) in slots.enumerated() {
            var options: [Candidate] = []
            for word in pools[slot.count] {
                var fits = true
                for (position, cell) in slot.enumerated() where letters[cell] != 0 && letters[cell] != word.letters[position] {
                    fits = false
                    break
                }
                if fits, !used.contains(word.family) {
                    options.append(word)
                    if options.count > 90 || options.count >= bestCount { break }
                }
            }
            if options.count < bestCount {
                bestCount = options.count
                bestIndex = index
                best = options
            }
            if bestCount == 0 { return false }
        }

        let slot = slots[bestIndex]
        var rest = slots
        rest.remove(at: bestIndex)

        let saved = slot.map { letters[$0] }
        for word in best.prefix(30) {
            for (position, cell) in slot.enumerated() { letters[cell] = word.letters[position] }
            used.insert(word.family)
            if fill(slots: rest, pools: pools, letters: &letters,
                    used: &used, steps: &steps, budget: budget) { return true }
            used.remove(word.family)
            for (position, cell) in slot.enumerated() { letters[cell] = saved[position] }
        }
        return false
    }
}
#endif
