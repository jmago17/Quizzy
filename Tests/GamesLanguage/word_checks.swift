// Anygram: regresión del 2026-12-15 sobre el puzzle español embebido (`AnygramDefault`, sin generar: barato).
// Hasta el 2026-12-22 esto corría sobre las variantes inglesas, borradas con el resto del inglés de los juegos.
func runWordLanguageChecks() {
    let a = AnygramDefault.puzzle!
    precondition(a.answers.count >= 8 && a.answers.count == a.entries.count)
    // Una palabra completada solo con letras reveladas cuenta como encontrada.
    let last = a.entries[a.entries.count - 1]
    let othersFound = Set(a.answers.filter { $0 != last.word })
    precondition(a.wordsCompleted(shown: [], found: othersFound).isEmpty)
    precondition(a.wordsCompleted(shown: Set(last.cells.dropLast()), found: othersFound).isEmpty)
    precondition(a.wordsCompleted(shown: Set(last.cells), found: othersFound) == [last.word])
    precondition(a.wordsCompleted(shown: Set(a.entries.flatMap(\.cells)), found: []).count == Set(a.answers).count)
    var cells: [GridCell: Character] = [:]
    for entry in a.entries {
        var counts = Dictionary(a.letters.map { ($0, 1) }, uniquingKeysWith: +)
        precondition(PuzzleLexicon.wordSet.contains(entry.word))
        for (cell, letter) in zip(entry.cells, entry.word) {
            precondition((0..<a.boardRows).contains(cell.row) && (0..<a.boardCols).contains(cell.col))
            precondition(cells[cell] == nil || cells[cell] == letter)
            cells[cell] = letter
            counts[letter, default: 0] -= 1
            precondition(counts[letter]! >= 0)
        }
    }
    print("PASS Anygram (embebido): palabras completadas con letras reveladas, cruces, multiplicidad de la rueda y diccionario")
}
