#if os(iOS)
//
//  MurdokuHard.swift — Kuizzy
//  Sabueso en Difícil (2026-12-22): cada sospechoso lleva además un objeto y hay que situar
//  también los objetos. Las pistas cruzan personas y objetos («Quien llevaba la cuerda estaba
//  al norte de Félix»), así que ninguna de las dos mitades se resuelve sola.
//
//  Solo lógica, sin SwiftUI: `Tests/SabuesoHard` compila este fichero tal cual.
//

import Foundation

extension MurdokuPuzzle {
    enum Level: String, CaseIterable, Sendable {
        case medium, hard
        var title: String {
            switch self {
            case .medium: AppLanguage.text("Medio", "Medium")
            case .hard: AppLanguage.text("Difícil", "Hard")
            }
        }
        /// Texto del menú: dice qué cambia, no solo el nivel.
        var menuTitle: String {
            switch self {
            case .medium: title
            case .hard: AppLanguage.text("Difícil · con objetos", "Hard · with items")
            }
        }
    }

    struct Item: Sendable, Hashable {
        let name: String
        let kind: MurdlePuzzle.WeaponKind
        /// «cuerda», «llave»: una sola palabra para la ficha. No se repite dentro de un caso
        /// porque los cinco objetos son siempre de clases distintas.
        var shortName: String { String(name.split(separator: " ").first ?? "") }
        /// «la cuerda náutica», «el veneno».
        var phrase: String {
            let feminine = ["cuerda", "pistola", "llave", "estatuilla"].contains(shortName.lowercased())
            return (feminine ? "la " : "el ") + name.lowercased()
        }
    }

    /// Quien aparece en una pista: un sospechoso o «quien llevaba» un objeto.
    enum Token: Sendable, Hashable {
        case person(Int), item(Int)
    }

    enum ItemClue: Sendable, Hashable {
        case inRoom(item: Int, room: Int)
        case cornerOfRoom(item: Int, room: Int)
        case besideObject(item: Int, object: Int)
        case onObject(item: Int, object: Int)
        case northOf(Token, Token)
        case westOf(Token, Token)

        var tokens: [Token] {
            switch self {
            case .inRoom(let i, _), .cornerOfRoom(let i, _), .besideObject(let i, _), .onObject(let i, _): [.item(i)]
            case .northOf(let a, let b), .westOf(let a, let b): [a, b]
            }
        }
    }

    var level: Level { items.isEmpty ? .medium : .hard }
    var killerItem: Item? {
        itemSolution.firstIndex(of: solution[killerIndex]).map { items[$0] }
    }

    func itemClueText(_ clue: ItemClue) -> String {
        func name(_ token: Token) -> String {
            switch token {
            case .person(let p): suspects[p]
            case .item(let i): "quien llevaba \(items[i].phrase)"
            }
        }
        let text = switch clue {
        case .inRoom(let i, let room): "\(name(.item(i))) estaba en la estancia \(rooms[room])."
        case .cornerOfRoom(let i, let room): "\(name(.item(i))) estaba en una esquina de la estancia \(rooms[room])."
        case .besideObject(let i, let object): "\(name(.item(i))) estaba junto \(objectPhrase(object, after: "a"))."
        case .onObject(let i, let object): "\(name(.item(i))) estaba justo en \(objectPhrase(object))."
        case .northOf(let a, let b): "\(name(a)) estaba al norte de \(name(b))."
        case .westOf(let a, let b): "\(name(a)) estaba a la izquierda de \(name(b))."
        }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: Generador

    static func generate(seed: UInt64, level: Level) -> MurdokuPuzzle {
        level == .hard ? generateHard(seed: seed) : generate(seed: seed)
    }

    /// Prueba escenas hasta dar con una buena. Todo caso devuelto se resuelve paso a paso con
    /// `MurdokuDeduction`, sin tantear; eso ya demuestra que la solución es única.
    static func generateHard(seed: UInt64) -> MurdokuPuzzle {
        var rng = SeededGenerator(seed: seed ^ 0x5341_4255_4553_4F48)
        var fallback: (puzzle: MurdokuPuzzle, flaws: Int)?
        for attempt in 0..<400 {
            guard let candidate = hardCandidate(seed: seed, rng: &rng) else { continue }
            if candidate.flaws == 0 { return candidate.puzzle }
            if fallback == nil || candidate.flaws < fallback!.flaws { fallback = candidate }
            if attempt >= 80, let fallback { return fallback.puzzle }
        }
        // Inalcanzable en la práctica (`Tests/SabuesoHard`): un caso Medio sigue siendo jugable.
        return fallback?.puzzle ?? generate(seed: seed)
    }

    private static func hardCandidate(seed: UInt64, rng: inout SeededGenerator) -> (puzzle: MurdokuPuzzle, flaws: Int)? {
        let size = 5
        let scene = makeScene(size: size, rng: &rng)
        // Un objeto de cada clase: cinco dibujos distintos y cinco palabras distintas.
        var kinds = Set<MurdlePuzzle.WeaponKind>()
        let items = rng.shuffled(scene.theme.weapons).filter { kinds.insert($0.kind).inserted }
            .map { Item(name: $0.name, kind: $0.kind) }
        guard items.count == size else { return nil }
        let holders = rng.shuffled(Array(0..<size))
        let itemCells = holders.map { scene.solution[$0] }

        func room(_ cell: GridCell) -> Int { scene.roomMap[cell.row][cell.col] }
        let murderRoom = room(scene.victim)
        guard scene.solution.filter({ room($0) == murderRoom }).count == 1,
              let killer = scene.solution.firstIndex(where: { room($0) == murderRoom }),
              let weapon = holders.firstIndex(of: killer) else { return nil }

        // `direct`: pistas que casi colocan a alguien ellas solas. Se intentan quitar las primeras.
        var direct: [Clue] = [], woven: [Clue] = []
        for person in 0..<size where person != killer {
            let cell = scene.solution[person], here = room(cell)
            direct.append(.inRoom(person: person, room: here))
            for other in scene.rooms.indices where other != here { woven.append(.notInRoom(person: person, room: other)) }
            if isRoomCorner(cell, room: here, roomMap: scene.roomMap) { direct.append(.cornerOfRoom(person: person, room: here)) }
            for object in scene.objects {
                if beside(cell, object.cell, scene.roomMap) { direct.append(.besideObject(person: person, object: object.id)) }
                if cell == object.cell { direct.append(.onObject(person: person, object: object.id)) }
            }
        }
        // Del arma del crimen no se da ninguna pista directa, igual que del asesino.
        for item in 0..<size where item != weapon {
            let cell = itemCells[item], here = room(cell)
            woven.append(.item(.inRoom(item: item, room: here)))
            if isRoomCorner(cell, room: here, roomMap: scene.roomMap) { direct.append(.item(.cornerOfRoom(item: item, room: here))) }
            for object in scene.objects {
                if beside(cell, object.cell, scene.roomMap) { woven.append(.item(.besideObject(item: item, object: object.id))) }
                if cell == object.cell { direct.append(.item(.onObject(item: item, object: object.id))) }
            }
        }
        let tokens: [(token: Token, cell: GridCell)] = (0..<size).map { (.person($0), scene.solution[$0]) }
            + (0..<size).map { (.item($0), itemCells[$0]) }
        for a in tokens {
            for b in tokens {
                if a.cell.row < b.cell.row {
                    if case .person(let p) = a.token, case .person(let q) = b.token { woven.append(.northOf(person: p, other: q)) }
                    else { woven.append(.item(.northOf(a.token, b.token))) }
                }
                if a.cell.col < b.cell.col {
                    if case .person(let p) = a.token, case .person(let q) = b.token { woven.append(.westOf(person: p, other: q)) }
                    else { woven.append(.item(.westOf(a.token, b.token))) }
                }
            }
        }

        let deduction = MurdokuDeduction(scene: scene)
        var clues = rng.shuffled(direct) + rng.shuffled(woven)
        guard deduction.solves(clues) else { return nil }
        // Quitar todo lo que sobre: lo que queda hace falta.
        var index = 0
        while index < clues.count {
            var without = clues
            without.remove(at: index)
            if deduction.solves(without) { clues = without } else { index += 1 }
        }

        var flaws = 0
        if clues.count > 10 { flaws += clues.count - 10 }
        let people = clues.filter { if case .item = $0 { false } else { true } }
        // Entrelazado: sin las pistas de objetos no se puede situar a los sospechosos.
        if deduction.solvesPeople(people) { flaws += 5 }
        // El asesino o su arma no pueden cantar por ser los únicos sin pista propia o sin mención.
        let own = Set(clues.compactMap(\.ownToken)), named = Set(clues.flatMap(\.tokens))
        for (group, guilty) in [((0..<size).map { Token.person($0) }, Token.person(killer)),
                                ((0..<size).map { Token.item($0) }, Token.item(weapon))] {
            if group.filter({ !own.contains($0) }) == [guilty] { flaws += 2 }
            if group.filter({ !named.contains($0) }) == [guilty] { flaws += 2 }
        }

        let report = scene.theme.victims[rng.int(scene.theme.victims.count)]
        let puzzle = MurdokuPuzzle(id: "murdoku-h-\(seed)", size: size, themeLabel: scene.theme.label,
                                   title: scene.theme.titles[rng.int(scene.theme.titles.count)],
                                   intro: scene.theme.intro.replacingOccurrences(of: "{victim}", with: report),
                                   cast: MurdokuCharacter.pick(seed: seed), rooms: scene.rooms, roomMap: scene.roomMap,
                                   victim: scene.victim, objects: scene.objects, clues: rng.shuffled(clues),
                                   solution: scene.solution, items: items, itemSolution: itemCells)
        return (puzzle, flaws)
    }

    static func beside(_ a: GridCell, _ b: GridCell, _ roomMap: [[Int]]) -> Bool {
        roomMap[a.row][a.col] == roomMap[b.row][b.col] && abs(a.row - b.row) + abs(a.col - b.col) == 1
    }
}

extension MurdokuPuzzle.Clue {
    /// A quién nombra la pista.
    var tokens: [MurdokuPuzzle.Token] {
        switch self {
        case .inRoom(let p, _), .notInRoom(let p, _), .aloneInRoom(let p, _), .besideObject(let p, _),
             .northOfObject(let p, _), .southOfObject(let p, _), .westOfObject(let p, _), .eastOfObject(let p, _),
             .onObject(let p, _), .cornerOfRoom(let p, _): [.person(p)]
        case .northOf(let a, let b), .westOf(let a, let b): [.person(a), .person(b)]
        case .item(let clue): clue.tokens
        }
    }
    /// De quién es la pista si lo relaciona con el plano (y no con otro sospechoso u objeto).
    var ownToken: MurdokuPuzzle.Token? { tokens.count == 1 ? tokens[0] : nil }
}

/// Solucionador que razona como una persona con el tablero delante: para cada sospechoso y cada
/// objeto guarda las casillas posibles y las va tachando. Nunca supone nada «a ver qué pasa»,
/// así que si llega al final el caso se resuelve sin adivinar (y tiene una sola solución).
///
/// Pasos: la pista en sí; uno por fila y por columna (también por parejas); en cada casilla con
/// objeto hay una persona y al revés; y una sola persona con la víctima.
struct MurdokuDeduction {
    private enum Rule { case cells(Int, UInt32), north(Int, Int), west(Int, Int) }
    private static let rows: [UInt32] = (0..<5).map { UInt32(0b11111) << UInt32($0 * 5) }
    private static let cols: [UInt32] = (0..<5).map { UInt32(0b00001_00001_00001_00001_00001) << UInt32($0) }

    private let scene: MurdokuPuzzle.Scene
    private let free: UInt32
    private let murderRoom: UInt32

    init(scene: MurdokuPuzzle.Scene) {
        self.scene = scene
        var free: UInt32 = (1 << 25) - 1
        free &= ~Self.bit(scene.victim)
        for object in scene.objects where object.kind.blocksPerson { free &= ~Self.bit(object.cell) }
        self.free = free
        let room = scene.roomMap[scene.victim.row][scene.victim.col]
        murderRoom = Self.mask(scene) { scene.roomMap[$0.row][$0.col] == room } & free
    }

    func solves(_ clues: [MurdokuPuzzle.Clue]) -> Bool {
        domains(clues).allSatisfy { $0.nonzeroBitCount == 1 }
    }
    /// Solo mira si quedan situados los sospechosos.
    func solvesPeople(_ clues: [MurdokuPuzzle.Clue]) -> Bool {
        domains(clues).prefix(5).allSatisfy { $0.nonzeroBitCount == 1 }
    }

    /// Casillas posibles de los 5 sospechosos y luego de los 5 objetos (bit = fila × 5 + columna).
    func domains(_ clues: [MurdokuPuzzle.Clue]) -> [UInt32] {
        var d = [UInt32](repeating: free, count: 10)
        var order: [Rule] = []
        for clue in clues {
            switch rule(clue) {
            case .cells(let token, let mask): d[token] &= mask
            case let relation: order.append(relation)
            }
        }
        var before: [UInt32] = []
        while before != d {
            before = d
            for relation in order {
                switch relation {
                case .north(let a, let b): Self.sort(&d, a, b, Self.rows)
                case .west(let a, let b): Self.sort(&d, a, b, Self.cols)
                case .cells: break
                }
            }
            for group in [0..<5, 5..<10] {
                Self.onePerLine(&d, group, Self.rows)
                Self.onePerLine(&d, group, Self.cols)
                // Una sola persona (y un solo objeto) en la estancia de la víctima.
                let able = group.filter { d[$0] & murderRoom != 0 }
                if able.count == 1 { d[able[0]] &= murderRoom }
                if let inside = group.first(where: { d[$0] != 0 && d[$0] & ~murderRoom == 0 }) {
                    for other in group where other != inside { d[other] &= ~murderRoom }
                }
            }
            // Donde no puede haber nadie no hay objeto, y al revés.
            let shared = d[0..<5].reduce(0, |) & d[5..<10].reduce(0, |)
            for token in 0..<10 { d[token] &= shared }
        }
        return d
    }

    private static func sort(_ d: inout [UInt32], _ a: Int, _ b: Int, _ lines: [UInt32]) {
        guard let last = lines.lastIndex(where: { d[b] & $0 != 0 }),
              let first = lines.firstIndex(where: { d[a] & $0 != 0 }) else { return }
        for line in last..<5 { d[a] &= ~lines[line] }
        for line in 0...first { d[b] &= ~lines[line] }
    }

    private static func onePerLine(_ d: inout [UInt32], _ group: Range<Int>, _ lines: [UInt32]) {
        func open(_ token: Int) -> [Int] { lines.indices.filter { d[token] & lines[$0] != 0 } }
        for token in group {
            let mine = open(token)
            if mine.count == 1 {
                for other in group where other != token { d[other] &= ~lines[mine[0]] }
            } else if mine.count == 2, let twin = group.first(where: { $0 != token && open($0) == mine }) {
                for other in group where other != token && other != twin { d[other] &= ~(lines[mine[0]] | lines[mine[1]]) }
            }
        }
        for line in lines {
            let able = group.filter { d[$0] & line != 0 }
            if able.count == 1 { d[able[0]] &= line }
        }
    }

    private static func bit(_ cell: GridCell) -> UInt32 { 1 << UInt32(cell.row * 5 + cell.col) }
    private static func mask(_ scene: MurdokuPuzzle.Scene, where test: (GridCell) -> Bool) -> UInt32 {
        MurdokuPuzzle.allCells(size: 5).reduce(0) { test($1) ? $0 | bit($1) : $0 }
    }

    private func rule(_ clue: MurdokuPuzzle.Clue) -> Rule {
        func room(_ token: Int, _ r: Int) -> Rule { .cells(token, Self.mask(scene) { scene.roomMap[$0.row][$0.col] == r }) }
        func corner(_ token: Int, _ r: Int) -> Rule {
            .cells(token, Self.mask(scene) { scene.roomMap[$0.row][$0.col] == r && MurdokuPuzzle.isRoomCorner($0, room: r, roomMap: scene.roomMap) })
        }
        func beside(_ token: Int, _ o: Int) -> Rule {
            .cells(token, Self.mask(scene) { MurdokuPuzzle.beside($0, scene.objects[o].cell, scene.roomMap) })
        }
        func index(_ token: MurdokuPuzzle.Token) -> Int {
            switch token { case .person(let p): p; case .item(let i): 5 + i }
        }
        func cell(_ o: Int) -> GridCell { scene.objects[o].cell }
        switch clue {
        // «La única persona»: aquí solo se usa la estancia (el Difícil no da esa pista).
        case .inRoom(let p, let r), .aloneInRoom(let p, let r): return room(p, r)
        case .notInRoom(let p, let r): return .cells(p, Self.mask(scene) { scene.roomMap[$0.row][$0.col] != r })
        case .cornerOfRoom(let p, let r): return corner(p, r)
        case .besideObject(let p, let o): return beside(p, o)
        case .onObject(let p, let o): return .cells(p, Self.bit(cell(o)))
        case .northOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.row < cell(o).row })
        case .southOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.row > cell(o).row })
        case .westOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.col < cell(o).col })
        case .eastOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.col > cell(o).col })
        case .northOf(let a, let b): return .north(a, b)
        case .westOf(let a, let b): return .west(a, b)
        case .item(.inRoom(let i, let r)): return room(5 + i, r)
        case .item(.cornerOfRoom(let i, let r)): return corner(5 + i, r)
        case .item(.besideObject(let i, let o)): return beside(5 + i, o)
        case .item(.onObject(let i, let o)): return .cells(5 + i, Self.bit(cell(o)))
        case .item(.northOf(let a, let b)): return .north(index(a), index(b))
        case .item(.westOf(let a, let b)): return .west(index(a), index(b))
        }
    }
}
#endif
