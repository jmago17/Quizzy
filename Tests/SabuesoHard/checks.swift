// Comprobador independiente: evalúa las pistas sobre posiciones reales (no usa `MurdokuDeduction`)
// y recorre las 14.400 colocaciones de personas y, para cada una posible, los 120 repartos de objetos.
func check(_ ok: Bool, _ what: String) { if !ok { print("FAIL \(what)"); exit(1) } }
func perms(_ v: [Int]) -> [[Int]] {
    v.isEmpty ? [[]] : v.flatMap { n in perms(v.filter { $0 != n }).map { [n] + $0 } }
}
let orders = perms(Array(0..<5))

/// `at[0..<5]` sospechosos, `at[5..<10]` objetos.
func holds(_ p: MurdokuPuzzle, _ clue: MurdokuPuzzle.Clue, _ at: [GridCell]) -> Bool {
    func corner(_ c: GridCell, _ r: Int) -> Bool {
        func out(_ y: Int, _ x: Int) -> Bool { y < 0 || x < 0 || y > 4 || x > 4 || p.roomMap[y][x] != r }
        return p.room(at: c) == r && (out(c.row - 1, c.col) || out(c.row + 1, c.col)) && (out(c.row, c.col - 1) || out(c.row, c.col + 1))
    }
    func next(_ c: GridCell, _ o: Int) -> Bool {
        let t = p.objects[o].cell
        return p.room(at: c) == p.room(at: t) && abs(c.row - t.row) + abs(c.col - t.col) == 1
    }
    func pos(_ t: MurdokuPuzzle.Token) -> GridCell { switch t { case .person(let i): at[i]; case .item(let i): at[5 + i] } }
    switch clue {
    case .inRoom(let a, let r): return p.room(at: at[a]) == r
    case .notInRoom(let a, let r): return p.room(at: at[a]) != r
    case .cornerOfRoom(let a, let r): return corner(at[a], r)
    case .besideObject(let a, let o): return next(at[a], o)
    case .onObject(let a, let o): return at[a] == p.objects[o].cell
    case .northOf(let a, let b): return at[a].row < at[b].row
    case .westOf(let a, let b): return at[a].col < at[b].col
    case .northOfObject(let a, let o): return at[a].row < p.objects[o].cell.row
    case .southOfObject(let a, let o): return at[a].row > p.objects[o].cell.row
    case .westOfObject(let a, let o): return at[a].col < p.objects[o].cell.col
    case .eastOfObject(let a, let o): return at[a].col > p.objects[o].cell.col
    case .item(let c):
        switch c {
        case .inRoom(let i, let r): return p.room(at: at[5 + i]) == r
        case .cornerOfRoom(let i, let r): return corner(at[5 + i], r)
        case .besideObject(let i, let o): return next(at[5 + i], o)
        case .onObject(let i, let o): return at[5 + i] == p.objects[o].cell
        case .northOf(let a, let b): return pos(a).row < pos(b).row
        case .westOf(let a, let b): return pos(a).col < pos(b).col
        case .carried(let a, let i): return at[a] == at[5 + i]
        }
    case .oneWithVictim: return (0..<5).filter { p.room(at: at[$0]) == p.victimRoom }.count == 1
    default: check(false, "pista no prevista: \(clue)"); return false
    }
}

// Reparto: nombres y oficios sin repetir, ninguno dentro de otro (las pistas buscan el nombre en el texto) y salen todos.
let cast = MurdokuCharacter.all
check(cast.count == 20 && Set(cast.map(\.name)).count == 20 && Set(cast.map(\.role.es)).count == 20, "reparto repetido")
for a in cast { for b in cast where a.name != b.name { check(!a.name.contains(b.name), "\(b.name) dentro de \(a.name)") } }
var seen: [Int: Int] = [:]
for s in 0..<4000 {
    let five = MurdokuCharacter.pick(seed: UInt64(s))
    check(Set(five).count == 5, "\(s): personaje repetido")
    five.forEach { seen[$0, default: 0] += 1 }
}
check(seen.count == 20 && seen.values.allSatisfy { (800...1200).contains($0) }, "reparto desigual: \(seen)")

// Catálogo de objetos: sin repetir, ninguna frase dentro de otra (las pistas la buscan en el texto),
// y en cada ambientación hay de sobra y salen todos los que tocan.
let catalog = MurdokuPuzzle.Item.all
check(catalog.count == MurdokuPuzzle.Item.Kind.allCases.count && Set(catalog.map(\.kind)).count == catalog.count
      && Set(catalog.map(\.shortName)).count == catalog.count, "catálogo de objetos")
for a in catalog { for b in catalog where a != b { check(!a.phrase.contains(b.phrase), "\(b.phrase) dentro de \(a.phrase)") } }
let settings = MurdokuSetting.all.map(\.id)
for item in catalog { check(item.notIn.isSubset(of: settings), "ambientación desconocida en \(item.name)") }
for theme in settings {
    var rng = SeededGenerator(seed: 7), out = Set<MurdokuPuzzle.Item>()
    for _ in 0..<600 {
        let five = MurdokuPuzzle.Item.pick(theme: theme, count: 5, rng: &rng)
        let families = five.map(\.family).filter { $0 != .other }
        check(five.count == 5 && Set(five).count == 5 && Set(families).count == families.count, "\(theme): objetos que se confunden")
        out.formUnion(five)
    }
    check(out == Set(catalog.filter { !$0.notIn.contains(theme) }), "\(theme): no salen todos")
}

// Tabla «quién llevaba qué».
do {
    typealias P = MurdokuCarryNotes.Pair
    var n = MurdokuCarryNotes()
    let p = P(person: 1, item: 2), a = GridCell(row: 0, col: 0), b = GridCell(row: 1, col: 1)
    func see(_ q: P, _ people: [Int: GridCell] = [:], _ items: [Int: GridCell] = [:]) -> MurdokuCarryNotes.Mark? { n.shown(q, people: people, items: items).mark }
    check(see(p) == nil && see(p, [1: a], [2: a]) == .yes && see(p, [1: a], [2: b]) == .no, "tabla: mapa")
    check(see(p, [1: a], [0: a]) == .no && see(p, [0: a], [2: a]) == .no && see(p, [1: a], [0: b]) == nil, "tabla: casilla ocupada")
    n.cycle(p); check(see(p) == .no && n.shown(p, people: [1: a], items: [2: a]).clash, "tabla: no")
    n.cycle(p); check(see(p) == .yes && see(P(person: 1, item: 0)) == .no && see(P(person: 3, item: 2)) == .no && see(P(person: 3, item: 0)) == nil, "tabla: sí")
    check(MurdokuCarryNotes(stored: n.stored) == n && n.stored == ["t1-2": "1"], "tabla: guardar")
    n.marks[P(person: 1, item: 0)] = .yes; check(n.shown(p, people: [:], items: [:]).clash, "tabla: dos síes")
    n.cycle(p); check(n.marks[p] == nil, "tabla: quitar")
}

/// La zona que se sombrea al tocar una pista = las casillas libres que la cumplen según `holds`, moviendo a quien nombra
/// (en las que comparan a dos, a cada uno con el otro en su sitio).
func checkZones(_ p: MurdokuPuzzle, _ truth: [GridCell]) {
    let blocked = Set(p.objects.filter { $0.kind.blocksPerson }.map(\.cell) + [p.victim])
    func at(_ t: MurdokuPuzzle.Token) -> Int { switch t { case .person(let i): i; case .item(let i): 5 + i } }
    for clue in p.clues {
        let tokens = clue.tokens
        for moving in tokens {
            var expected = Set<GridCell>()
            for row in 0..<5 { for col in 0..<5 {
                let cell = GridCell(row: row, col: col); var pos = truth; pos[at(moving)] = cell
                if case .aloneInRoom(_, let r) = clue { if !blocked.contains(cell), p.room(at: cell) == r { expected.insert(cell) } }
                else if !blocked.contains(cell), holds(p, clue, pos) { expected.insert(cell) }
            } }
            let zone = p.zone(of: clue) { $0 == moving ? nil : truth[at($0)] }
            check(zone == expected && expected.contains(truth[at(moving)]), "zona de «\(p.clueText(clue))»")
        }
        if tokens.count == 2 { check(p.zone(of: clue) { _ in nil } == nil, "zona sin nadie colocado") }
    }
}
for s in 0..<500 { let p = MurdokuPuzzle.generate(seed: UInt64(s) &* 7919); check(!p.clues.contains(.oneWithVictim), "Fácil no lleva la regla"); checkZones(p, p.solution) }

// El diario del 2026-12-23 no cambia (Josu ya lo tenía delante); solo se lee distinto el «junto a».
let last = MurdokuPuzzle.generate(seed: 20_261_223 * 131 + 241, level: .medium)
check(last.title == "El último aplauso" && last.clues.count == 9 && last.killer == "Elías", "cambió el diario del 23")
check(last.clueText(last.clues[7]) == "Lucía estaba en la estancia Tramoya, junto a la lámpara.", last.clueText(last.clues[7]))

// El del 2026-12-25 tampoco (el primero con el límite de pistas vagas es el del 26).
let vague = MurdokuPuzzle.generate(seed: 20_261_225 * 131 + 241, level: .medium)
check(vague.title == "La noche de Mare Tranquillitatis" && vague.clues.count == 9 && vague.vagueness > 0
      && vague.clueText(vague.clues[1]) == "Quien llevaba la llave inglesa estaba al norte de quien llevaba el cuchillo.", "cambió el diario del 25")
let range = Int(CommandLine.arguments[1])!..<Int(CommandLine.arguments[2])!
// Los diarios de los dos años siguientes, sin pistas vagas de más ni repetidas (repartidos entre los procesos).
let part = min(3, range.lowerBound / max(1, range.count))
for year in [2026, 2027, 2028] { for month in 1...12 { for day in 1...31 where year * 10_000 + month * 100 + day > 20_261_225 && day % 4 == part {
    let p = MurdokuPuzzle.generate(seed: UInt64(year * 10_000 + month * 100 + day) * 131 + 241, level: .medium)
    check(p.vagueness == 0 && p.repetitions == 0, "diario \(year)-\(month)-\(day): vagas \(p.vagueness), repetidas \(p.repetitions)")
} } }
for level in [MurdokuPuzzle.Level.medium, .hard] {
var repeated = 0, vagues = 0, counts: [Int: Int] = [:], itemClues = 0, soloKiller = 0, looseWithoutItems = 0, compared = 0, linked = 0, rounds = 0, slow = 0.0, total = 0.0
for s in range {
    let seed = UInt64(s) &* 0x9E37_79B9 &+ UInt64(s)
    let t0 = Date()
    let p = MurdokuPuzzle.generate(seed: seed, level: level)
    let dt = Date().timeIntervalSince(t0); slow = max(slow, dt); total += dt
    check(p.level == level && p.id == "murdoku-\(level == .hard ? "h" : "m")-\(seed)" && p.items.count == 5, "\(seed): no salió un caso \(level)")
    check(Set(p.itemSolution) == Set(p.solution), "\(seed): cada persona un objeto")
    check(p.killerItem != nil, "\(seed): arma del crimen")
    let again = MurdokuPuzzle.generate(seed: seed, level: level)
    check(again.clues == p.clues && again.solution == p.solution && again.items == p.items, "\(seed): no es determinista")
    let truth = p.solution + p.itemSolution
    check(p.clues.allSatisfy { holds(p, $0, truth) }, "\(seed): pista falsa")
    checkZones(p, truth)
    check(p.clues.last == .oneWithVictim && p.clues.filter { $0 == .oneWithVictim }.count == 1, "\(seed): falta la regla de la víctima, la última")
    check(p.zone(of: .oneWithVictim) { _ in nil }?.contains(p.solution[p.killerIndex]) == true, "\(seed): zona de la víctima")
    for clue in p.clues { let t = p.clueText(clue); check(!t.contains(" de el ") && !t.contains(" a el ") && t.hasSuffix("."), "texto: \(t)") }

    if p.repetitions > 0, seed > 2_654_220_454 { repeated += 1 }
    if level == .medium, p.vagueness > 0, seed > 20_261_225 * 131 + 241 { vagues += 1 }

    // Fuerza bruta.
    let blocked = Set(p.objects.filter { $0.kind.blocksPerson }.map(\.cell) + [p.victim])
    let people = p.clues.filter { if case .item = $0 { false } else { true } }
    let items = p.clues.filter { if case .item = $0 { true } else { false } }
    var solutions = 0, placements = 0
    for r in orders { for c in orders {
        let who = (0..<5).map { GridCell(row: r[$0], col: c[$0]) }
        guard !who.contains(where: blocked.contains), who.filter({ p.room(at: $0) == p.victimRoom }).count == 1,
              people.allSatisfy({ holds(p, $0, who) }) else { continue }
        placements += 1
        for h in orders where items.allSatisfy({ holds(p, $0, who + h.map { who[$0] }) }) { solutions += 1 }
    } }
    check(solutions == 1, "\(seed): \(solutions) soluciones")
    if placements > 1 { looseWithoutItems += 1 }
    let own = Set(p.clues.compactMap(\.ownToken))
    if (0..<5).filter({ !own.contains(.person($0)) }) == [p.killerIndex] { soloKiller += 1 }
    compared += p.clues.filter { $0.tokens.count == 2 && !$0.isLink }.count; linked += p.clues.filter(\.isLink).count
    counts[p.clues.count, default: 0] += 1; itemClues += items.count
    if s < 2 { print("\(level) \(seed): \(p.killer) con \(p.killerItem!.phrase) en \(p.rooms[p.victimRoom])\n  " + p.clues.map(p.clueText).joined(separator: "\n  ")) }
}
let n = range.count
check(repeated * 100 <= n, "\(level): \(repeated)/\(n) casos con pistas que se pisan")
check(vagues * 100 <= n, "\(level): \(vagues)/\(n) casos con pistas vagas de más")
print("\(level) \(range): pistas \(counts.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: " ")); de objeto \(Double(itemClues) / Double(n)); comparaciones \(Double(compared) / Double(n)); «llevaba» \(Double(linked) / Double(n)); necesitan los objetos \(looseWithoutItems)/\(n); asesino delatado \(soloKiller)/\(n); con pistas que se pisan \(repeated)/\(n); vagas de más \(vagues)/\(n); generar media \(Int(total / Double(n) * 1000)) ms, máx \(Int(slow * 1000)) ms")
}
