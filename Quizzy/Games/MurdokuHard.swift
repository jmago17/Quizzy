#if os(iOS)
//
//  MurdokuHard.swift — Kuizzy
//  Niveles de Sabueso y casos con objetos (2026-12-22): en Medio y Difícil cada sospechoso lleva
//  además un objeto y hay que situar también los objetos. Las pistas cruzan personas y objetos
//  («Quien llevaba la cuerda estaba al norte de Félix»), así que ninguna mitad se resuelve sola.
//  Medio: casi todas las pistas hablan del plano, y alguna dice quién llevaba qué.
//  Difícil: casi todo son comparaciones entre personas y objetos.
//
//  Solo lógica, sin SwiftUI: `Tests/SabuesoHard` compila este fichero tal cual.
//

import Foundation

extension MurdokuPuzzle {
    /// Fácil: solo personas. Medio (el diario desde el 2026-12-22) y Difícil: cada una lleva además un objeto.
    enum Level: String, CaseIterable, Sendable {
        case easy, medium, hard
        /// El de cada día y el que sale si no se elige otro.
        static let daily = Level.medium
        var title: String {
            switch self {
            case .easy: AppLanguage.text("Fácil", "Easy")
            case .medium: AppLanguage.text("Medio", "Medium")
            case .hard: AppLanguage.text("Difícil", "Hard")
            }
        }
        /// Texto del menú: el que se sale de lo normal lo dice.
        var menuTitle: String {
            self == .easy ? AppLanguage.text("\(title) · sin objetos", "\(title) · no items") : title
        }
        /// Serie de tiempos propia. Fácil conserva la del juego (`nil`), donde están los tiempos de cuando era el diario;
        /// el récord de la portada sale de la del nivel diario (`PuzzleKind.dailySample`).
        var sample: String? { self == .easy ? nil : "murdoku-\(rawValue)" }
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
        /// Solo en Medio: «Nadia llevaba el cable».
        case carried(person: Int, item: Int)

        var tokens: [Token] {
            switch self {
            case .inRoom(let i, _), .cornerOfRoom(let i, _), .besideObject(let i, _), .onObject(let i, _): [.item(i)]
            case .northOf(let a, let b), .westOf(let a, let b): [a, b]
            case .carried(let p, let i): [.person(p), .item(i)]
            }
        }
    }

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
        case .besideObject(let i, let object): "\(name(.item(i))) estaba \(besidePhrase(object))."
        case .onObject(let i, let object): "\(name(.item(i))) estaba justo en \(objectPhrase(object))."
        case .northOf(let a, let b): "\(name(a)) estaba al norte de \(name(b))."
        case .westOf(let a, let b): "\(name(a)) estaba a la izquierda de \(name(b))."
        case .carried(let p, let i): "\(suspects[p]) llevaba \(items[i].phrase)."
        }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: Generador

    static func generate(seed: UInt64, level: Level) -> MurdokuPuzzle {
        level == .easy ? generate(seed: seed) : generateWithItems(seed: seed, level: level)
    }

    /// Prueba escenas hasta dar con una buena. Todo caso devuelto se resuelve paso a paso con
    /// `MurdokuDeduction`, sin tantear; eso ya demuestra que la solución es única.
    static func generateWithItems(seed: UInt64, level: Level) -> MurdokuPuzzle {
        var rng = SeededGenerator(seed: seed ^ (level == .hard ? 0x5341_4255_4553_4F48 : 0x5341_4255_4553_4F4D))
        var fallback: (puzzle: MurdokuPuzzle, flaws: Int)?
        // El Medio con las pistas vagas limitadas descarta más escenas, pero cada intento cuesta mucho menos.
        let strict = level == .medium && seed > lastVagueSeed
        let patience = strict ? 1_500 : seed > lastLooseSeed ? 240 : 80
        for attempt in 0..<(strict ? 2_000 : 400) {
            guard let candidate = candidate(seed: seed, level: level, rng: &rng) else { continue }
            if candidate.flaws == 0 { return candidate.puzzle }
            if fallback == nil || candidate.flaws < fallback!.flaws { fallback = candidate }
            if attempt >= patience, let fallback { return fallback.puzzle }
        }
        // Inalcanzable en la práctica (`Tests/SabuesoHard`): un caso Fácil sigue siendo jugable.
        return fallback?.puzzle ?? generate(seed: seed)
    }

    private static func candidate(seed: UInt64, level: Level, rng: inout SeededGenerator) -> (puzzle: MurdokuPuzzle, flaws: Int)? {
        let size = 5
        let scene = makeScene(size: size, rng: &rng)
        let items = Item.pick(theme: scene.theme.id, count: size, rng: &rng)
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
        // Se intentan quitar por orden: lo de delante es lo que menos queda.
        var clues: [Clue]
        if level == .hard {
            clues = rng.shuffled(direct) + rng.shuffled(woven)
        } else {
            // «Al norte del sofá»: hablan del plano, pero dicen poco; como mucho, un par.
            var bearings: [Clue] = []
            for person in 0..<size {
                let cell = scene.solution[person]
                // El asesino también tiene pistas de estas (no dicen su estancia): si no, ser el
                // único sin ninguna lo delataría.
                if person == killer {
                    bearings += scene.rooms.indices.filter { $0 != murderRoom }.map { .notInRoom(person: person, room: $0) }
                }
                for object in scene.objects {
                    if cell.row < object.cell.row { bearings.append(.northOfObject(person: person, object: object.id)) }
                    if cell.row > object.cell.row { bearings.append(.southOfObject(person: person, object: object.id)) }
                    if cell.col < object.cell.col { bearings.append(.westOfObject(person: person, object: object.id)) }
                    if cell.col > object.cell.col { bearings.append(.eastOfObject(person: person, object: object.id)) }
                }
            }
            func compares(_ clue: Clue) -> Bool { clue.ownToken == nil }
            let links = rng.shuffled((0..<size).filter { $0 != weapon }).prefix(2)
                .map { Clue.item(.carried(person: holders[$0], item: $0)) }
            let plan = direct + woven.filter { !compares($0) }
            if seed > lastVagueSeed {
                // Las vagas se limitan ya al repartir: nada de objeto contra objeto y una sola «no estaba en…» o parecida.
                let relations = rng.shuffled(woven.filter { compares($0) && $0.namesPerson }).prefix(3)
                let own = rng.shuffled(plan + bearings)
                let wide = own.filter { deduction.reach($0) >= wideReach }.prefix(1)
                let narrow = own.filter { deduction.reach($0) < wideReach }
                clues = rng.shuffled(links + relations + wide + narrow.filter(\.isBeside).prefix(2)
                    + narrow.filter(\.isBearing).prefix(3) + narrow.filter { !$0.isBeside && !$0.isBearing })
            } else {
                let relations = rng.shuffled(woven.filter(compares))
                bearings = rng.shuffled(bearings)
                clues = relations.dropFirst(5) + bearings.dropFirst(3)
                    + rng.shuffled(plan + links + relations.prefix(5) + bearings.prefix(3))
            }
        }
        guard deduction.solves(clues) else { return nil }
        // Quitar todo lo que sobre: lo que queda hace falta.
        var index = 0
        while index < clues.count {
            var without = clues
            without.remove(at: index)
            if deduction.solves(without) { clues = without } else { index += 1 }
        }

        var flaws = 0
        let limit = level == .hard ? 10 : 9
        if clues.count > limit { flaws += clues.count - limit }
        if level == .medium { flaws += max(0, clues.filter { $0.ownToken == nil && !$0.isLink }.count - 3) }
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

        // Medio: tres pistas para la misma persona se hacen pesadas.
        if level == .medium, Dictionary(grouping: clues.compactMap(\.ownToken), by: { $0 }).values.contains(where: { $0.count > 2 }) { flaws += 1 }

        let report = scene.theme.victims[rng.int(scene.theme.victims.count)]
        let puzzle = MurdokuPuzzle(id: "murdoku-\(level == .hard ? "h" : "m")-\(seed)", level: level, size: size, themeLabel: scene.theme.label,
                                   title: scene.theme.titles[rng.int(scene.theme.titles.count)],
                                   intro: scene.theme.intro.replacingOccurrences(of: "{victim}", with: report),
                                   cast: MurdokuCharacter.pick(seed: seed), rooms: scene.rooms, roomMap: scene.roomMap,
                                   victim: scene.victim, objects: scene.objects, clues: rng.shuffled(clues) + [.oneWithVictim],
                                   solution: scene.solution, items: items, itemSolution: itemCells)
        // Los casos hasta el diario del 2026-12-23 se quedan como estaban (ese día ya se estaba jugando).
        if seed > lastLooseSeed { flaws += puzzle.repetitions }
        if level == .medium, seed > lastVagueSeed { flaws += puzzle.vagueness }
        return (puzzle, flaws)
    }

    /// Semilla del Sabueso diario del 2026-12-23 (`PuzzleSeed.daily`).
    private static let lastLooseSeed: UInt64 = 20_261_223 * 131 + 241
    /// La del 2026-12-25: hasta ese día el Medio no limitaba las pistas vagas.
    private static let lastVagueSeed: UInt64 = 20_261_225 * 131 + 241
    /// Desde cuántas casillas libres (de unas 20) una pista apenas señala nada.
    private static let wideReach = 9

    /// Defectos de un Medio demasiado abstracto (2026-12-25): más de dos pistas vagas (comparar a dos, o dejar 9 casillas o más),
    /// comparar dos objetos sin nombrar a nadie, o ninguna que deje a alguien o algo en una o dos casillas para empezar.
    var vagueness: Int {
        let reach = clues.filter { $0.ownToken != nil }.map { zone(of: $0, placed: { _ in nil })?.count ?? 25 }
        let compared = clues.filter { $0.tokens.count == 2 && !$0.isLink }
        return max(0, compared.count + reach.filter { $0 >= Self.wideReach }.count - 2)
            + compared.filter { !$0.namesPerson }.count + (reach.contains { $0 <= 2 } ? 0 : 1)
    }

    /// Pistas que se pisan (2026-12-23): dos que señalan la misma casilla única, más de dos «junto a», o decir quién
    /// llevaba un objeto cuando otra pista ya lo deja a él, o al objeto, en una o dos casillas.
    var repetitions: Int {
        var spots: [Token: Int] = [:], pinned: [GridCell] = [], besides = 0
        for clue in clues {
            if clue.isBeside { besides += 1 }
            guard let token = clue.ownToken, let zone = zone(of: clue, placed: { _ in nil }) else { continue }
            spots[token] = min(spots[token] ?? 25, zone.count)
            if zone.count == 1 { pinned += zone }
        }
        let wasted = clues.filter { clue in clue.isLink && clue.tokens.contains { (spots[$0] ?? 25) <= 2 } }.count
        return pinned.count - Set(pinned).count + max(0, besides - 2) + wasted
    }

    static func beside(_ a: GridCell, _ b: GridCell, _ roomMap: [[Int]]) -> Bool {
        roomMap[a.row][a.col] == roomMap[b.row][b.col] && abs(a.row - b.row) + abs(a.col - b.col) == 1
    }
}

extension MurdokuPuzzle {
    /// Casillas donde puede estar quien nombra la pista SOLO por lo que dice esa pista (y porque ahí cabe alguien):
    /// «al sur de la mesa» son todas las filas de debajo. Las que comparan a dos necesitan a uno de los dos
    /// colocado: la zona es la del otro. `nil` si aún no se puede señalar nada.
    func zone(of clue: Clue, placed: (Token) -> GridCell?) -> Set<GridCell>? {
        func target(_ object: Int) -> GridCell { objects[object].cell }
        func compare(_ a: Token, _ b: Token, _ before: (GridCell, GridCell) -> Bool) -> Set<GridCell>? {
            switch (placed(a), placed(b)) {
            case (nil, let b?): free { before($0, b) }
            case (let a?, nil): free { before(a, $0) }
            default: nil
            }
        }
        func free(_ test: (GridCell) -> Bool) -> Set<GridCell> {
            let blocked = objects.filter(\.kind.blocksPerson).map(\.cell) + [victim]
            return Set(Self.allCells(size: size).filter { !blocked.contains($0) && test($0) })
        }
        switch clue {
        case .inRoom(_, let r), .aloneInRoom(_, let r), .item(.inRoom(_, let r)): return free { room(at: $0) == r }
        case .notInRoom(_, let r): return free { room(at: $0) != r }
        case .oneWithVictim: return free { room(at: $0) == victimRoom }
        case .cornerOfRoom(_, let r), .item(.cornerOfRoom(_, let r)):
            return free { room(at: $0) == r && Self.isRoomCorner($0, room: r, roomMap: roomMap) }
        case .besideObject(_, let o), .item(.besideObject(_, let o)): return free { Self.beside($0, target(o), roomMap) }
        case .onObject(_, let o), .item(.onObject(_, let o)): return free { $0 == target(o) }
        case .northOfObject(_, let o): return free { $0.row < target(o).row }
        case .southOfObject(_, let o): return free { $0.row > target(o).row }
        case .westOfObject(_, let o): return free { $0.col < target(o).col }
        case .eastOfObject(_, let o): return free { $0.col > target(o).col }
        case .northOf(let a, let b): return compare(.person(a), .person(b)) { $0.row < $1.row }
        case .westOf(let a, let b): return compare(.person(a), .person(b)) { $0.col < $1.col }
        case .item(.northOf(let a, let b)): return compare(a, b) { $0.row < $1.row }
        case .item(.westOf(let a, let b)): return compare(a, b) { $0.col < $1.col }
        case .item(.carried(let p, let i)): return compare(.person(p), .item(i)) { $0 == $1 }
        }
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
        case .oneWithVictim: []
        }
    }
    /// De quién es la pista si lo relaciona con el plano (y no con otro sospechoso u objeto).
    var ownToken: MurdokuPuzzle.Token? { tokens.count == 1 ? tokens[0] : nil }
    var isBeside: Bool {
        switch self {
        case .besideObject, .item(.besideObject): true
        default: false
        }
    }
    /// «Al norte del sofá» y las otras tres direcciones respecto a un mueble.
    var isBearing: Bool {
        switch self {
        case .northOfObject, .southOfObject, .westOfObject, .eastOfObject: true
        default: false
        }
    }
    var namesPerson: Bool { tokens.contains { if case .person = $0 { true } else { false } } }
    /// «X llevaba Y».
    var isLink: Bool { if case .item(.carried) = self { true } else { false } }
}

/// Solucionador que razona como una persona con el tablero delante: para cada sospechoso y cada
/// objeto guarda las casillas posibles y las va tachando. Nunca supone nada «a ver qué pasa»,
/// así que si llega al final el caso se resuelve sin adivinar (y tiene una sola solución).
///
/// Pasos: la pista en sí; uno por fila y por columna (también por parejas); en cada casilla con
/// objeto hay una persona y al revés; y una sola persona con la víctima.
struct MurdokuDeduction {
    private enum Rule { case cells(Int, UInt32), north(Int, Int), west(Int, Int), same(Int, Int) }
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

    /// Casillas libres que deja una pista por sí sola; las que comparan a dos no señalan ninguna.
    func reach(_ clue: MurdokuPuzzle.Clue) -> Int {
        if case .cells(_, let mask) = rule(clue) { (mask & free).nonzeroBitCount } else { 25 }
    }

    /// Vueltas completas de razonamiento hasta cerrar el caso: medida relativa de dificultad.
    func rounds(_ clues: [MurdokuPuzzle.Clue]) -> Int { propagate(clues).rounds }
    /// Casillas posibles de los 5 sospechosos y luego de los 5 objetos (bit = fila × 5 + columna).
    func domains(_ clues: [MurdokuPuzzle.Clue]) -> [UInt32] { propagate(clues).domains }

    private func propagate(_ clues: [MurdokuPuzzle.Clue]) -> (domains: [UInt32], rounds: Int) {
        var rounds = 0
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
            before = d; rounds += 1
            for relation in order {
                switch relation {
                case .north(let a, let b): Self.sort(&d, a, b, Self.rows)
                case .west(let a, let b): Self.sort(&d, a, b, Self.cols)
                case .same(let a, let b): let both = d[a] & d[b]; d[a] = both; d[b] = both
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
        return (d, rounds)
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
        // «La única persona»: aquí solo se usa la estancia (con objetos no se da esa pista).
        case .inRoom(let p, let r), .aloneInRoom(let p, let r): return room(p, r)
        case .notInRoom(let p, let r): return .cells(p, Self.mask(scene) { scene.roomMap[$0.row][$0.col] != r })
        case .cornerOfRoom(let p, let r): return corner(p, r)
        case .besideObject(let p, let o): return beside(p, o)
        case .onObject(let p, let o): return .cells(p, Self.bit(cell(o)))
        case .northOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.row < cell(o).row })
        case .southOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.row > cell(o).row })
        case .westOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.col < cell(o).col })
        case .eastOfObject(let p, let o): return .cells(p, Self.mask(scene) { $0.col > cell(o).col })
        case .oneWithVictim: return .cells(0, ~0)   // ya va siempre en `propagate`
        case .northOf(let a, let b): return .north(a, b)
        case .westOf(let a, let b): return .west(a, b)
        case .item(.inRoom(let i, let r)): return room(5 + i, r)
        case .item(.cornerOfRoom(let i, let r)): return corner(5 + i, r)
        case .item(.besideObject(let i, let o)): return beside(5 + i, o)
        case .item(.onObject(let i, let o)): return .cells(5 + i, Self.bit(cell(o)))
        case .item(.northOf(let a, let b)): return .north(index(a), index(b))
        case .item(.westOf(let a, let b)): return .west(index(a), index(b))
        case .item(.carried(let p, let i)): return .same(p, 5 + i)
        }
    }
}
#endif
