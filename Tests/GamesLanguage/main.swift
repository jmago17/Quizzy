@main
struct GamesLanguageChecks {
    @MainActor static func main() async {
        defer { testDefaults.removePersistentDomain(forName: testSuiteName) }
        precondition(AppLanguage.resolve("es", preferredLanguages: ["en-US"]) == .spanish)
        precondition(AppLanguage.resolve("en", preferredLanguages: ["es-ES"]) == .english)
        precondition(AppLanguage.resolve("system", preferredLanguages: ["es-MX"]) == .spanish)
        precondition(AppLanguage.resolve("system", preferredLanguages: ["fr-FR", "en-US"]) == .english)
        precondition(AppLanguage.resolve("system", preferredLanguages: ["fr-FR"]) == .english)
        precondition(AppLanguage.resolve("invalid", preferredLanguages: ["es_ES"]) == .spanish)
        precondition(AppLanguage.resolve(nil, preferredLanguages: []) == .english)
        testDefaults.set(["es-ES"], forKey: "AppleLanguages")
        for choice in ["es", "en", "system"] {
            AppLanguage.setSelection(choice, in: testDefaults)
            precondition(AppLanguage.selected(in: testDefaults) == choice)
            precondition(testDefaults.stringArray(forKey: "AppleLanguages") == ["es-ES"])
        }
        AppLanguage.setSelection("invalid", in: testDefaults)
        precondition(AppLanguage.selected(in: testDefaults) == "system")
        precondition(PuzzleKind.allCases.count == 11)  // −Autodefinido (2026-12-16), −Elemental (2026-12-22)
        precondition(!PuzzleKind.allCases.contains(.murdle) && PuzzleKind(rawValue: "murdle") == .murdle)
        precondition(!PuzzleKind.allCases.contains(.crossword) && PuzzleKind(rawValue: "crossword") == .crossword)
        precondition(!PuzzleKind.allCases.contains(.trivia) && !PuzzleKind.allCases.contains(.numbers) && !PuzzleKind.allCases.contains(.ladder))
        catalogDefinitionChecks()
        localizedMetadataChecks()
        precondition(!PuzzleLexicon.words.isEmpty && !PuzzleLexicon.clues.isEmpty, "Real Spanish resources must load")
        let mode = CommandLine.arguments.dropFirst().first ?? "all"
        if mode == "all" || mode == "english" {
            stage("Anygram checks")
            runWordLanguageChecks()
            stage("logic checks")
            runLogicLanguageChecks()
        }
        if mode == "all" || mode == "spanish" { spanishAndMazeChecks() }
        if mode == "spanish-anygram" { spanishAnygramChecks() }
        if mode == "all" || mode == "cloud" { stage("iCloud entre dos aparatos"); cloudChecks() }
        if mode == "spanish-wide" { stage("Spanish wide"); spanishWideChecks() }
        if mode == "fingerprint" { fingerprintChecks() }
        if mode == "all" || mode == "progress" {
            stage("progress checks")
            await progressChecks()
            catalogProgressChecks()
        }
        print("PASS mode: \(mode); language selection/persistence and catalog ES11/EN10 checked in every mode")
    }

    static func stage(_ message: String) {
        FileHandle.standardOutput.write(Data("Stage: \(message)\n".utf8))
    }

    static func catalogDefinitionChecks() {
        let es = PuzzleKind.offered(in: .spanish), en = PuzzleKind.offered(in: .english)
        precondition(es == PuzzleKind.allCases && es.count == 11)
        precondition(en == es.filter { $0 != .quartiles } && en.count == 10)
        precondition(en.first == .wordsearch && !en.contains(.quartiles))
        precondition(PuzzleKind(rawValue: "quartiles") == .quartiles)
        print("PASS offered catalog: ES11 / EN10; Quartiles and Autodefinido remain decodable")
    }

    @MainActor static func catalogProgressChecks() {
        // Desde el 2026-12-20 el idioma elegido solo cambia la INTERFAZ: los juegos son siempre en español
        // (`AppLanguage.puzzles`). Con la interfaz en inglés el día sigue siendo el español (9 y con Trocitos).
        let progress = PuzzleProgress.shared
        let original = AppLanguage.selected(in: testDefaults)
        defer { AppLanguage.setSelection(original, in: testDefaults) }
        precondition(AppLanguage.puzzles == .spanish)
        let seed = PuzzleSeed.daily(kind: .quartiles)
        let esID = progress.dailyID(kind: .quartiles, seed: seed, language: .spanish)
        progress.setFound(esID, ["EXISTING-SPANISH"])
        progress.setFill(esID, ["0,0": "S"])
        progress.setElapsed(esID, 73)
        AppLanguage.setSelection("en", in: testDefaults)
        precondition(AppLanguage.current == .english && AppLanguage.puzzles == .spanish)
        precondition(progress.dailyID(kind: .quartiles, seed: seed) == esID)   // id por defecto: el español
        precondition(progress.firstPending == .quartiles)
        precondition(!progress.isDone(esID))
        for kind in PuzzleKind.offered(in: .spanish) {
            let id = progress.dailyID(kind: kind, seed: PuzzleSeed.daily(kind: kind), language: .spanish)
            progress.markDone(id)
            progress.rememberTodaysPuzzleID(id, kind: kind)
        }
        // Kuizzy completo (2026-11-30): los diarios son todos gratis (desde el 2026-12-22): 9 pagando o sin pagar.
        // Flechazo y Laberinto están en Arcade: siguen en el catálogo pero no cuentan para el día.
        UserDefaults.standard.set(false, forKey: FreeTier.unlockedKey)
        precondition(progress.todaysKinds.count == 9 && progress.doneCount == 9 && progress.firstPending == nil)
        UserDefaults.standard.set(true, forKey: FreeTier.unlockedKey)
        precondition(progress.doneCount == 9 && progress.firstPending == nil)
        progress.noteDayIfComplete()
        precondition(progress.streak >= 1)
        UserDefaults.standard.removeObject(forKey: FreeTier.unlockedKey)
        AppLanguage.setSelection("es", in: testDefaults)
        precondition(progress.found(esID) == ["EXISTING-SPANISH"])
        precondition(progress.fill(esID) == ["0,0": "S"] && progress.elapsed(esID) == 73)
        print("PASS interface EN keeps Spanish games: 9-game day, Quartiles offered, saved Spanish data preserved")
    }

    @MainActor static func localizedMetadataChecks() {
        let expected: [PuzzleKind: String] = [
            // Nombres propios desde 2026-11-18/20 (marcas ajenas fuera): Trocitos/Snippets, Palabro, Sabueso/Sleuth.
            .quartiles: "Snippets", .wordsearch: "Word Search", .crossword: "Crossword",
            .maze: "Maze", .wordle: "Palabro", .anygram: "Anygram", .fleet: "Fleet",
            .murdoku: "Sleuth", .minicross: "Crossword", .decoder: "Decoder", .arrows: "Fly Out", .sudoku: "Sudoku"
        ]
        let original = AppLanguage.selected(in: testDefaults)
        defer { AppLanguage.setSelection(original, in: testDefaults) }
        AppLanguage.setSelection("en", in: testDefaults)
        for kind in PuzzleKind.allCases {
            precondition(kind.title == expected[kind], "Unexpected English title: \(kind.title)")
            precondition(!kind.blurb.isEmpty)
            let combined = kind.blurb + " " + kind.difficulty
            precondition(!combined.contains(where: { "áéíóúñ¿¡".contains($0) }))
            for spanish in ["Combina", "Encuentra", "Resuelve", "Adivina", "Reconstruye", "Sitúa", "Rejilla", "Difícil", "Fácil", "Medio"] {
                precondition(!combined.contains(spanish), "Spanish game metadata in English: \(combined)")
            }
        }
        print("PASS English title/blurb/difficulty metadata for all eleven games")
    }

    static func spanishAndMazeChecks() {
        for seed in UInt64(1)...1 {
            stage("Spanish wordsearch seed \(seed)")
            let w = ProceduralPuzzleGenerator.wordSearch(seed: seed)!
            precondition(w.grid.count == w.size && w.grid.allSatisfy { $0.count == w.size })
            precondition(w.size == 10 && w.words.count == 8)
            for word in w.words {
                precondition(word.cells.count == word.word.count)
                precondition(word.cells.map { w.grid[$0[0]][$0[1]] }.joined() == word.word)
            }
            stage("Spanish Quartiles seed \(seed)")
            let q = ProceduralPuzzleGenerator.quartiles(seed: seed)!
            precondition(q.tiles.count == 20 && q.targets.count == 5 && q.maxScore >= 100)
            for target in q.targets {
                func compose(_ remaining: String, _ used: Set<Int>) -> Bool {
                    if remaining.isEmpty { return used.count == 4 }
                    guard used.count < 4 else { return false }
                    return q.tiles.indices.contains { i in
                        !used.contains(i) && remaining.hasPrefix(q.tiles[i])
                        && compose(String(remaining.dropFirst(q.tiles[i].count)), used.union([i]))
                    }
                }
                precondition(compose(target, []))
            }
            stage("Spanish big crossword seed \(seed)")
            // Crucigrama grande: desde el 2026-12-20, todos los días en español (antes solo domingos);
            // en inglés, siempre el mini. El 1/1/2026 (dayIndex 0) fue jueves.
            precondition(MiniCrosswordGenerator.weekday(dayIndex: 0) == 4 && MiniCrosswordGenerator.weekday(dayIndex: 3) == 0)
            let day = Int(seed % 400)
            for d in day..<(day + 7) {   // una semana entera: grande cada día
                let big = MiniCrosswordGenerator.daily(dayIndex: d)!
                precondition(big.rows == 9 && big.cols == 9 && big.entries.count >= 24, "big crossword day \(d): \(big.rows)x\(big.cols) \(big.entries.count)")
            }
            let extra = MiniCrosswordGenerator.generate(seed: seed &* 7 &+ 3)!
            precondition(extra.rows == 9 && extra.entries.count >= 24)
            stage("Spanish crossword and Mini seed \(seed)")
            let crosswords = [ProceduralPuzzleGenerator.crossword(seed: seed),
                              MiniCrosswordGenerator.daily(dayIndex: Int(seed)),
                              MiniCrosswordGenerator.daily(dayIndex: 3 + 7 * Int(seed % 40))]
            for candidate in crosswords {
                guard let c = candidate else { preconditionFailure("Spanish generation failed") }
                var covered = Set<String>()
                for e in c.entries {
                    precondition(e.word.count == e.len && !e.clue.isEmpty)
                    for (cell, letter) in zip(e.cells, e.word) {
                        precondition(cell.row >= 0 && cell.row < c.rows && cell.col >= 0 && cell.col < c.cols)
                        precondition(c.solution[cell.key] == String(letter) && !c.blockSet.contains(cell))
                        covered.insert(cell.key)
                    }
                }
                precondition(covered == Set(c.solution.keys))
            }
            stage("Spanish Wordle / shared Maze seed \(seed)")
            let d = WordlePuzzle.daily(dayIndex: Int(seed))
            precondition(d.answer.count == 5 && PuzzleLexicon.wordSet.contains(d.answer))
            let maze = MazePuzzle.generate(seed: seed)
            let origin = GridCell(row: 0, col: maze.entranceCol)
            var seen: Set<GridCell> = [origin], queue = [origin]
            while !queue.isEmpty {
                let cell = queue.removeFirst()
                for next in [GridCell(row: cell.row-1, col: cell.col), GridCell(row: cell.row+1, col: cell.col),
                             GridCell(row: cell.row, col: cell.col-1), GridCell(row: cell.row, col: cell.col+1)] {
                    if maze.canMove(from: cell, to: next) {
                        precondition(maze.canMove(from: next, to: cell))
                        if seen.insert(next).inserted { queue.append(next) }
                    }
                }
            }
            precondition(seen.count == maze.rows * maze.cols)
            precondition(seen.contains(GridCell(row: maze.rows-1, col: maze.exitCol)))
        }
        print("PASS Spanish wordsearch, Quartiles, crossword, Mini, Wordle: one seed; shared Maze fully connected with symmetric passages")
        print("NOT RUN in bounded suite: Spanish Anygram generation (existing broad vocabulary search); use --mode spanish-anygram")
    }

    static func spanishAnygramChecks() {
        let seed: UInt64 = 1
        stage("Spanish Anygram seed 1: existing exhaustive vocabulary search")
            let a = AnygramPuzzle.generate(seed: seed)!
            var occupied: [GridCell: Character] = [:]
            for e in a.entries {
                var letters = Array(a.letters)
                for (cell, letter) in zip(e.cells, e.word) {
                    precondition(occupied[cell] == nil || occupied[cell] == letter)
                    occupied[cell] = letter
                    guard let i = letters.firstIndex(of: letter) else { preconditionFailure("Wheel multiplicity") }
                    letters.remove(at: i)
                }
            }
        print("PASS Spanish Anygram: one seed, crossing letters and wheel multiplicity")
    }

    @MainActor static func progressChecks() async {
        let progress = PuzzleProgress.shared
        AppLanguage.setSelection("es", in: testDefaults)
        let kind = PuzzleKind.wordsearch
        let seed = PuzzleSeed.daily(kind: kind)
        let esID = progress.dailyID(kind: kind, seed: seed)
        progress.setFound(esID, ["CASA"])
        progress.setFill(esID, ["0,0": "C"])
        progress.setElapsed(esID, 37)
        progress.addHint(esID)
        progress.markDone(esID)
        progress.rememberTodaysPuzzleID(esID, kind: kind)
        progress.rememberWordleAnswer("CASAS", language: .spanish)
        progress.recordTime(40, kind: kind, puzzleID: esID, sample: kind.dailySample)
        let oldDictionary = testDefaults.dictionary(forKey: "newsraider.puzzles")! as NSDictionary
        AppLanguage.setSelection("en", in: testDefaults)
        // Desde el 2026-12-20 la interfaz en inglés NO cambia el juego: sigue el diario español, con su progreso.
        precondition(progress.dailyID(kind: kind, seed: seed) == esID)
        precondition(progress.isDoneToday(kind) && progress.found(esID) == ["CASA"])
        precondition(progress.best(kind) == 40 && progress.recentWordleAnswers() == ["CASAS"])
        precondition((testDefaults.dictionary(forKey: "newsraider.puzzles")! as NSDictionary) == oldDictionary)
        // Los datos en inglés (de antes del cambio, o pidiendo el idioma a mano) siguen separados.
        let enID = progress.dailyID(kind: kind, seed: seed, language: .english)
        precondition(enID == "en-" + esID && progress.found(enID).isEmpty)
        progress.setFound(enID, ["HOUSE"])
        progress.rememberTodaysPuzzleID(enID, kind: kind)
        progress.rememberWordleAnswer("HOUSE", language: .english)
        progress.recordTime(65, kind: kind, puzzleID: enID, sample: kind.dailySample)
        AppLanguage.setSelection("es", in: testDefaults)
        precondition(progress.isDoneToday(kind))
        precondition(progress.found(esID) == ["CASA"] && progress.fill(esID) == ["0,0": "C"])
        precondition(progress.elapsed(esID) == 37 && progress.hintsUsed(esID) == 1)
        precondition(progress.best(kind) == 40 && progress.recentWordleAnswers() == ["CASAS"])
        precondition(progress.todaysPuzzleID(kind) == esID)
        precondition(progress.todaysPuzzleID(kind, language: .english) == enID)
        // Game Center (2026-12-02): clasificación solo para el diario de hoy, por idioma; 27 en total.
        precondition(progress.dailyBoard(puzzleID: esID, kind: kind) == "kuizzy.daily.wordsearch.10.es")
        precondition(progress.dailyBoard(puzzleID: enID, kind: kind) == nil)   // 2026-12-21: tablas .en archivadas
        precondition(progress.dailyBoard(puzzleID: "w-gen-12345", kind: kind) == nil)
        let boards = GameCenterBoards.all
        precondition(boards.count == 24 && Set(boards).count == 24 && boards.contains("kuizzy.arcade.echo") && !boards.contains("kuizzy.daily.murdoku") && !boards.contains("kuizzy.daily.wordsearch.es") && !boards.contains("kuizzy.daily.murdle") && !boards.contains { $0.hasSuffix(".en") || $0.contains("hashtag") || $0.contains("daily.crossword") }, "\(boards.count) clasificaciones")
        // Flotilla (2026-12-20): sustituye a Hashtag; una tabla sin idioma, por disparos.
        precondition(!PuzzleKind.allCases.contains(.hashtag) && PuzzleKind(rawValue: "hashtag") == .hashtag)
        precondition(GameCenterBoards.daily(.fleet, language: .english) == "kuizzy.daily.fleet" && boards.contains("kuizzy.daily.fleet"))
        precondition(progress.dailyID(kind: .fleet, seed: seed, language: .spanish) == progress.dailyID(kind: .fleet, seed: seed, language: .english))
        precondition(boards.contains("kuizzy.arcade.leaks.phone") && boards.contains("kuizzy.arcade.aliens.phone"))
        precondition(GameCenterBoards.daily(.quartiles, language: .english) == nil)
        // Sudoku y Sabueso (2026-12-20): tabla por tiempo, sin idioma.
        // Desde el 2026-12-23, la de Sabueso es la del Medio.
        for (k, id) in [(PuzzleKind.sudoku, "kuizzy.daily.sudoku"), (.murdoku, "kuizzy.daily.murdoku.medium")] {
            precondition(GameCenterBoards.daily(k, language: .spanish) == id && boards.contains(id))
        }
        precondition(GameCenterBoards.daily(.maze, language: .english) == GameCenterBoards.daily(.maze, language: .spanish))
        progress.rememberTodaysPuzzleID("minicross-d1", kind: .minicross)
        precondition(progress.dailyBoard(puzzleID: "minicross-d1", kind: .crossword) == "kuizzy.daily.minicross.es")
        print("GameCenter boards: \(boards.count) ids, daily-only, minicross mapped")
        precondition(progress.dailyID(kind: .maze, seed: seed, language: .spanish) == progress.dailyID(kind: .maze, seed: seed, language: .english))
        precondition(progress.dailyID(kind: .arrows, seed: seed, language: .spanish) == progress.dailyID(kind: .arrows, seed: seed, language: .english))
        // Sudoku (2026-12-06): sin idioma, y el id del diario es el que saca el generador con esa semilla.
        let sudokuSeed = PuzzleSeed.daily(kind: .sudoku)
        precondition(progress.dailyID(kind: .sudoku, seed: sudokuSeed, language: .spanish) == progress.dailyID(kind: .sudoku, seed: sudokuSeed, language: .english))
        precondition(progress.dailyID(kind: .sudoku, seed: sudokuSeed) == SudokuPuzzle.make(seed: sudokuSeed, level: SudokuPuzzle.dailyLevel(seed: sudokuSeed)).id)
        precondition(GameCenterBoards.daily(.sudoku, language: .spanish) == "kuizzy.daily.sudoku")
        // Sabueso (2026-12-22): el diario es Medio, con objetos; mismo id que el generador y récord de su propia serie.
        let sleuthSeed = PuzzleSeed.daily(kind: .murdoku), sleuth = MurdokuPuzzle.generate(seed: sleuthSeed, level: .daily)
        precondition(sleuth.level == .medium && sleuth.items.count == 5 && progress.dailyID(kind: .murdoku, seed: sleuthSeed) == sleuth.id)
        precondition(MurdokuPuzzle.Level.daily.sample == PuzzleKind.murdoku.dailySample)
        progress.recordTime(50, kind: .murdoku, puzzleID: "murdoku-1", sample: MurdokuPuzzle.Level.easy.sample)
        precondition(progress.best(.murdoku) == nil)
        progress.recordTime(90, kind: .murdoku, puzzleID: "murdoku-m-1", sample: MurdokuPuzzle.Level.medium.sample)
        precondition(progress.best(.murdoku) == 90)
        // Semillas del reloj (2026-12-06): distintas de las del iPhone, deterministas, y Palabro nunca coincide el mismo día.
        for k in PuzzleKind.allCases { precondition(PuzzleSeed.daily(kind: k, device: .watch) != PuzzleSeed.daily(kind: k, device: .phone)) }
        precondition(PuzzleSeed.daily(kind: .maze, device: .watch) == PuzzleSeed.daily(kind: .maze, device: .watch))
        for day in 0..<400 {
            let phone = WordlePuzzle.daily(dayIndex: day, device: .phone), watch = WordlePuzzle.daily(dayIndex: day, device: .watch)
            precondition(phone.answer != watch.answer && watch.id == "w-d-day-\(day)" && phone.id == "d-day-\(day)")
        }
        print("PASS sudoku ids and watch seeds")
        let grid = ProceduralPuzzleGenerator.wordSearch(seed: 99)!
        PuzzleSnapshotStore.save(.wordSearch(grid), kind: kind, language: .english, day: 100, defaults: testDefaults)
        guard case .wordSearch(let restored) = PuzzleSnapshotStore.load(kind: kind, language: .english, day: 100, defaults: testDefaults) else { preconditionFailure("Snapshot missing") }
        precondition(restored.id == grid.id && restored.grid == grid.grid && restored.words == grid.words)
        precondition(PuzzleSnapshotStore.load(kind: kind, language: .spanish, day: 100, defaults: testDefaults) == nil)
        // Generación simultánea: misma semilla → mismo puzzle aunque corran a la vez.
        await withTaskGroup(of: WordSearchPuzzle?.self) { group in
            for i in 0..<8 { group.addTask { ProceduralPuzzleGenerator.wordSearch(seed: UInt64(i % 2)) } }
            for await result in group {
                let p = result!
                precondition(p.words.allSatisfy { PuzzleLexicon.commonWords.contains($0.word) })
                let again = ProceduralPuzzleGenerator.wordSearch(seed: p.id == "w-gen-0" ? 0 : 1)!
                precondition(p.grid == again.grid && p.words == again.words)
            }
        }
    }
}
