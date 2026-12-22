// Compiled with source-extracted MurdokuPuzzle models, Foundation,
// GridCell, SeededGenerator, PuzzleLanguage, and AppLanguage by the test runner.
func runLogicLanguageChecks() {
    precondition(MurdokuSetting.all.count == 5)
    func permutations(_ values: [Int]) -> [[Int]] {
        if values.isEmpty { return [[]] }
        return values.flatMap { n in permutations(values.filter { $0 != n }).map { [n] + $0 } }
    }
    let orders = permutations(Array(0..<5))
    func valid(_ p: MurdokuPuzzle, _ cells: [GridCell], _ clue: MurdokuPuzzle.Clue) -> Bool {
        switch clue {
        case .inRoom(let a, let r): return p.room(at: cells[a]) == r
        case .notInRoom(let a, let r): return p.room(at: cells[a]) != r
        case .aloneInRoom(let a, let r): return p.room(at: cells[a]) == r && cells.filter { p.room(at: $0) == r }.count == 1
        case .item, .oneWithVictim: preconditionFailure("el Fácil no lleva objetos ni la regla de la víctima")   // Medio y Difícil: Tests/SabuesoHard
        case .northOf(let a, let b): return cells[a].row < cells[b].row
        case .westOf(let a, let b): return cells[a].col < cells[b].col
        case .besideObject(let a, let b):
            let x = cells[a], y = p.objects[b].cell
            return p.room(at: x) == p.room(at: y) && abs(x.row-y.row) + abs(x.col-y.col) == 1
        case .northOfObject(let a, let b): return cells[a].row < p.objects[b].cell.row
        case .southOfObject(let a, let b): return cells[a].row > p.objects[b].cell.row
        case .westOfObject(let a, let b): return cells[a].col < p.objects[b].cell.col
        case .eastOfObject(let a, let b): return cells[a].col > p.objects[b].cell.col
        case .onObject(let a, let b): return cells[a] == p.objects[b].cell
        case .cornerOfRoom(let a, let r):
            let c = cells[a]
            func outside(_ row: Int, _ col: Int) -> Bool {
                row < 0 || col < 0 || row >= p.size || col >= p.size || p.roomMap[row][col] != r
            }
            return p.room(at: c) == r && (outside(c.row-1,c.col) || outside(c.row+1,c.col)) && (outside(c.row,c.col-1) || outside(c.row,c.col+1))
        }
    }
    for seed in UInt64(0)..<16 {
        let p = MurdokuPuzzle.generate(seed: seed)
        precondition(p.id == "murdoku-\(seed)")
        precondition(p.roomMap.count == 5 && p.roomMap.allSatisfy { $0.count == 5 && $0.allSatisfy { (0..<5).contains($0) } })
        precondition(Set(p.solution.map(\.row)).count == 5 && Set(p.solution.map(\.col)).count == 5)
        precondition(!p.solution.contains(p.victim))
        precondition(p.solution.filter { p.room(at: $0) == p.victimRoom }.count == 1)
        precondition(p.objects.allSatisfy { !$0.kind.blocksPerson || !p.solution.contains($0.cell) })
        precondition(p.clues.allSatisfy { valid(p, p.solution, $0) })
        var solutions = 0
        for rows in orders { for cols in orders {
            let cells = (0..<5).map { GridCell(row: rows[$0], col: cols[$0]) }
            if p.clues.allSatisfy({ valid(p, cells, $0) }) { solutions += 1 }
        } }
        precondition(solutions == 1)
        precondition(p.clues.allSatisfy { !p.clueText($0).isEmpty })
    }
    print("PASS: 16 Murdoku cases with exhaustive unique-solution checks")
}
