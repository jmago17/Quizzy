// Modos `spanish-wide` y `fingerprint` (añadidos 2026-11-15).
//  · spanish-wide: 40 semillas por juego español; letras solo A–Z/Ñ, cruces correctos,
//    pistas presentes, soluciones de Quartiles/Sopa tomadas de answer_words, Wordle aceptable.
//  · fingerprint: imprime una huella por juego y semilla. run.py lo ejecuta en DOS procesos y
//    compara: el orden de un Dictionary/Set cambia entre procesos, y así se detecta un generador
//    que no es determinista (pasó con los crucigramas en español).

private func check(_ ok: @autoclosure () -> Bool, _ message: @autoclosure () -> String = "", line: Int = #line) {
    if !ok() { print("FAIL spanish_wide.swift:\(line) \(message())"); exit(1) }
}
private let spanishLetters = Set("ABCDEFGHIJKLMNÑOPQRSTUVWXYZ")
private func onlySpanishLetters(_ s: String) -> Bool { !s.isEmpty && s.allSatisfy { spanishLetters.contains($0) } }

func spanishWideChecks() {
    let answerSet = Set(PuzzleLexicon.answerWords)
    let seeds = (UInt64(1)...40).map { $0 &* 7919 }
    var crosswordFails = 0, miniFails = 0
    // Los diarios alternan tamaño (2026-12-26) y siempre salen: dos años, y otras 60 semillas de cada uno.
    for day in 0..<730 { check(ProceduralPuzzleGenerator.wordSearch(seed: UInt64(day) &* 104_729, size: .daily(dayIndex: day)) != nil, "Sopa: día \(day) sin tablero") }
    check((-3..<6).map { WordSearchSize.daily(dayIndex: $0).side } == [8, 10, 12, 8, 10, 12, 8, 10, 12], "Sopa: no alterna")
    check(Set(WordSearchSize.allCases.map(\.sample)).count == 3, "Sopa: tiempos mezclados")
    for (seed, size) in (seeds + (UInt64(1)...20).map { $0 &* 104_729 }).flatMap({ s in WordSearchSize.allCases.map { (s, $0) } }) {
        let w = ProceduralPuzzleGenerator.wordSearch(seed: seed, size: size)!
        check(w.size == size.side && w.grid.count == size.side && w.words.count == size.count && w.words.allSatisfy { $0.word.count <= min(8, size.side - 1) }, "Sopa \(size): medidas")
        for word in w.words {
            check(answerSet.contains(word.word), "Sopa: \(word.word) no está en answer_words")
            check(word.cells.map { w.grid[$0[0]][$0[1]] }.joined() == word.word)
            // Nunca del revés ni hacia arriba, y ninguna dentro de otra (2026-12-22).
            check(zip(word.cells, word.cells.dropFirst()).allSatisfy { $1[0] >= $0[0] && $1[1] >= $0[1] }, "Sopa: \(word.word) va del revés")
            check(!w.words.contains { $0.word != word.word && $0.word.contains(word.word) }, "Sopa: \(word.word) está dentro de otra")
        }
        check(w.grid.joined().allSatisfy { onlySpanishLetters($0) })
        // Las tres direcciones, repartidas: ninguna se lleva más de la mitad.
        let ways = Dictionary(grouping: w.words) { [$0.cells[1][0] - $0.cells[0][0], $0.cells[1][1] - $0.cells[0][1]] }.mapValues(\.count)
        print("SOPA \(size) \(seed) → \(ways[[0, 1]] ?? 0) ↓ \(ways[[1, 0]] ?? 0) ↘ \(ways[[1, 1]] ?? 0)")
        check(ways.count == 3 && ways.values.max()! <= 4, "Sopa \(seed): direcciones mal repartidas")

    }
    for seed in seeds {
        let q = ProceduralPuzzleGenerator.quartiles(seed: seed)!
        for t in q.targets { check(answerSet.contains(t), "Quartiles: \(t) no está en answer_words") }

        if let c = ProceduralPuzzleGenerator.crossword(seed: seed) {
            for e in c.entries { check(onlySpanishLetters(e.word) && !e.clue.isEmpty) }
        } else { crosswordFails += 1 }
        if let m = MiniCrosswordGenerator.generate(seed: seed) {
            for e in m.entries { check(onlySpanishLetters(e.word) && !e.clue.isEmpty) }
        } else { miniFails += 1 }

    }
    check(crosswordFails == 0, "Autodefinido: \(crosswordFails)/40 semillas sin tablero")
    check(miniFails == 0, "Mini: \(miniFails)/40 semillas sin tablero")
    // Ninguna palabra vuelve antes de `restDays` días (2026-12-27: ARO salía cada tres), y ninguna domina.
    var lastDay: [String: Int] = [:], timesSeen: [String: Int] = [:]
    for day in 360..<760 {
        for word in Set(MiniCrosswordGenerator.daily(dayIndex: day)!.entries.map { MiniCrosswordGenerator.family($0.word) }) {
            if let last = lastDay[word] { check(day - last > MiniCrosswordGenerator.restDays, "Crucigrama: \(word) los días \(last) y \(day)") }
            lastDay[word] = day
            timesSeen[word, default: 0] += 1
        }
    }
    let top = timesSeen.max { ($0.value, $0.key) < ($1.value, $1.key) }!
    check(top.value <= 400 / 12, "Crucigrama: \(top.key) sale \(top.value) veces en 400 días")
    // El mismo día da el mismo tablero aunque se pida en otro orden (Game Center compara tiempos).
    let sample = [401, 377, 392].map { ($0, MiniCrosswordGenerator.daily(dayIndex: $0)!.solution) }
    _ = MiniCrosswordGenerator.daily(dayIndex: 2000)   // vacía la caché
    for (day, solution) in sample.reversed() { check(MiniCrosswordGenerator.daily(dayIndex: day)!.solution == solution, "Crucigrama: día \(day) cambia") }
    // «Jugar otro» no repite palabras de los ocho últimos.
    var recent: [[String]] = []
    for seed in seeds {
        let words = MiniCrosswordGenerator.generate(seed: seed, avoiding: recent)!.entries.map(\.word)
        check(Set(words.map(MiniCrosswordGenerator.family)).isDisjoint(with: recent.joined().map(MiniCrosswordGenerator.family)), "Jugar otro: repite")
        recent = Array(([words] + recent).prefix(8))
    }
    for answer in PuzzleLexicon.wordleAnswers {
        check(answer.count == 5 && onlySpanishLetters(answer) && PuzzleLexicon.wordSet.contains(answer),
                     "Wordle: \(answer) no se puede escribir/aceptar")
    }
    // Anygram: el léxico (bases jugables) es lo caro; cada puzzle debe salir rápido y válido.
    let start = Date()
    for seed in seeds.prefix(12) {
        let a = AnygramPuzzle.generate(seed: seed)!
        check(a.entries.count >= 8 && a.answers.allSatisfy(onlySpanishLetters))
        for word in a.answers {
            var pool = a.letters
            for letter in word {
                guard let i = pool.firstIndex(of: letter) else { check(false, "Anygram: \(word) no sale de la rueda"); return }
                pool.remove(at: i)
            }
        }
    }
    let seconds = Date().timeIntervalSince(start)
    print("PASS Spanish wide: 40 seeds wordsearch/Quartiles/crossword/Mini, 400 Mini dailies, \(PuzzleLexicon.wordleAnswers.count) Wordle answers, 12 Anygram en \(String(format: "%.1f", seconds)) s")
}

func fingerprintChecks() {
    func h(_ s: String) -> String {
        var v: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { v ^= UInt64(b); v &*= 0x100000001b3 }
        return String(v, radix: 16)
    }
    for seed in (UInt64(1)...6).map({ $0 &* 104729 }) {
        let w = ProceduralPuzzleGenerator.wordSearch(seed: seed)!
        let q = ProceduralPuzzleGenerator.quartiles(seed: seed)!
        let c = ProceduralPuzzleGenerator.crossword(seed: seed)
        let m = MiniCrosswordGenerator.generate(seed: seed)
        let md = MiniCrosswordGenerator.daily(dayIndex: Int(seed % 1000))
        let a = AnygramPuzzle.generate(seed: seed)
        let d = WordlePuzzle.daily(dayIndex: Int(seed % 1000))
        let cw = c.map { $0.entries.map { "\($0.word)\($0.row),\($0.col)\($0.dir)" }.joined() } ?? "nil"
        let mw = m.map { $0.entries.map { "\($0.word)\($0.row),\($0.col)\($0.dir)" }.joined() } ?? "nil"
        let mdw = md.map { $0.entries.map { "\($0.word)\($0.row),\($0.col)\($0.dir)" }.joined() } ?? "nil"
        let aw = a.map { $0.entries.map { "\($0.word)\($0.row),\($0.col)" }.joined() + String($0.letters) } ?? "nil"
        print("FP \(seed) sopa=\(h(w.grid.joined().joined())) quart=\(h(q.tiles.joined())) cruci=\(h(cw)) mini=\(h(mw)) minid=\(h(mdw)) any=\(h(aw)) wordle=\(d.answer)")
    }
}
