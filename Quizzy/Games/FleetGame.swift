#if os(iOS)
//
//  FleetGame.swift — Flotilla en el iPhone (2026-12-20, sustituye a Hashtag). Reglas y generador: `FleetModel.swift`.
//
//  Tocar una casilla la marca como objetivo (hasta 3); «Disparar» gasta la ronda y revela los tiros uno a uno.
//  Mantener pulsada una casilla apunta «agua» a mano (nota del jugador, no cuenta). Lo de alrededor de un barco
//  hundido se marca como agua solo. Se guarda en `PuzzleProgress.found` (rondas) y `fill` (notas).
//

import SwiftUI

struct FleetGame: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let puzzle: FleetPuzzle
    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var session: FleetSession
    @State private var targets: [Int] = []
    @State private var notes: Set<Int> = []
    /// Tiros de la última ronda aún sin revelar (animación).
    @State private var hidden: Set<Int> = []
    @State private var firing = false
    @State private var finished = false
    @State private var result: PZResult?
    @State private var toast: PZToast?

    init(puzzle: FleetPuzzle) {
        self.puzzle = puzzle
        _session = State(initialValue: FleetSession(puzzle: puzzle))
    }

    private static let n = FleetPuzzle.size
    private var tint: Color { PZ.color(.fleet) }
    private static let sea = Color(hex: 0x2B7FB0)

    var body: some View {
        let _ = languageSelection
        GeometryReader { geo in
            let side = boardSide(in: geo.size)
            VStack(spacing: PZSpace.md) {
                stats
                fleetLegend
                board(side: side)
                fireButton
            }
            .frame(maxWidth: side)
            .padding(.horizontal, PZSpace.screenH)
            .padding(.top, PZSpace.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        // Fondo del color del mar, no del juego: el resplandor ámbar sobre el tablero azul no casaba (Josu, 2026-12-20).
        // El ámbar se queda en lo que se toca (objetivos y «Disparar»), como una boya.
        .background(PZGameBackdrop(color: Self.sea))
        .pzGameTitle(PuzzleKind.fleet.title)
        .pzRules(.fleet)
        .sheet(item: $result) { PZResultSheet(result: $0) }
        .pzToast($toast)
        .onAppear(perform: load)
    }

    /// Tablero (con la fila y la columna de pistas) cuadrado: lo que dejan el ancho y el alto, tope 520.
    private func boardSide(in size: CGSize) -> CGFloat {
        let width = size.width - 2 * PZSpace.screenH
        // 230 = marcador, flota, botón y separaciones.
        return max(260, min(width, size.height - 230, 520))
    }

    // MARK: Marcador

    private var stats: some View {
        HStack(alignment: .bottom) {
            PZStat(label: AppLanguage.text("Ronda", "Round"), value: "\(min(session.rounds.count + 1, FleetPuzzle.rounds))/\(FleetPuzzle.rounds)")
            Spacer()
            PZStat(label: AppLanguage.text("Disparos", "Shots"), value: "\(session.shots.count)", alignment: .center)
            Spacer()
            PZStat(label: AppLanguage.text("Hundidos", "Sunk"), value: "\(visibleSunk)/\(puzzle.ships.count)", alignment: .trailing)
        }
    }

    /// Hundidos según lo que ya se ve (durante la animación no se adelanta).
    private var visibleSunk: Int { puzzle.ships.indices.filter(isVisiblySunk).count }

    private func isVisiblySunk(_ ship: Int) -> Bool {
        puzzle.ships[ship].allSatisfy { session.shots.contains($0) && !hidden.contains($0) }
    }

    /// Barcos de la flota, de mayor a menor; los hundidos, en rojo y tachados.
    private var fleetLegend: some View {
        HStack(spacing: PZSpace.lg) {
            ForEach(puzzle.ships.indices, id: \.self) { s in
                let sunk = isVisiblySunk(s)
                HStack(spacing: 2) {
                    ForEach(0..<puzzle.ships[s].count, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(sunk ? Color(hex: 0xE0533D) : PZColor.ink.opacity(0.75))
                            .frame(width: 16, height: 11)
                    }
                }
                .overlay { if sunk { Rectangle().fill(.white.opacity(0.85)).frame(height: 1.5) } }
                .opacity(sunk ? 0.9 : 1)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppLanguage.text("Flota: \(visibleSunk) de \(puzzle.ships.count) barcos hundidos",
                                             "Fleet: \(visibleSunk) of \(puzzle.ships.count) ships sunk"))
    }

    // MARK: Tablero

    private enum Look: Equatable { case sea, island, target, water, autoWater, note, hit, sunk, ghost }

    private func look(_ i: Int) -> Look {
        if puzzle.islands.contains(i) { return .island }
        if targets.contains(i) { return .target }
        if session.shots.contains(i) {
            if hidden.contains(i) { return .target }
            guard let s = puzzle.ship(at: i) else { return .water }
            return isVisiblySunk(s) ? .sunk : .hit
        }
        if finished && session.lost && puzzle.shipCells.contains(i) { return .ghost }
        if visibleKnownWater.contains(i) { return .autoWater }
        if notes.contains(i) { return .note }
        return .sea
    }

    /// Agua sabida por barcos hundidos ya revelados.
    private var visibleKnownWater: Set<Int> {
        var water = Set<Int>()
        for s in puzzle.ships.indices where isVisiblySunk(s) {
            for c in puzzle.ships[s] { for nb in FleetPuzzle.neighbours(c) where !puzzle.shipCells.contains(nb) { water.insert(nb) } }
        }
        return water.subtracting(puzzle.islands)
    }

    /// Una pista del borde se apaga cuando ya se han tocado todas las casillas de barco de esa línea.
    private func lineDone(row: Int? = nil, col: Int? = nil) -> Bool {
        let cells = (0..<(Self.n * Self.n)).filter { i in row.map { FleetPuzzle.row(i) == $0 } ?? (FleetPuzzle.col(i) == col!) }
        let hits = cells.filter { session.shots.contains($0) && !hidden.contains($0) && puzzle.shipCells.contains($0) }.count
        let count = row.map { puzzle.rowCounts[$0] } ?? puzzle.colCounts[col!]
        return hits == count
    }

    private func board(side: CGFloat) -> some View {
        let gap: CGFloat = 3
        let cell = (side - gap * CGFloat(Self.n)) / CGFloat(Self.n + 1)
        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                Color.clear.frame(width: cell, height: cell)
                ForEach(0..<Self.n, id: \.self) { c in clue(puzzle.colCounts[c], done: lineDone(col: c), size: cell) }
            }
            ForEach(0..<Self.n, id: \.self) { r in
                HStack(spacing: gap) {
                    clue(puzzle.rowCounts[r], done: lineDone(row: r), size: cell)
                    ForEach(0..<Self.n, id: \.self) { c in square(r * Self.n + c, size: cell) }
                }
            }
        }
        .padding(PZSpace.sm)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [Color(hex: 0x123A52), Color(hex: 0x0B2436)], startPoint: .top, endPoint: .bottom))
                .overlay { RoundedRectangle(cornerRadius: 18).stroke(LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
                .shadow(color: .black.opacity(0.4), radius: 10, y: 5)
        }
        .frame(maxWidth: .infinity)
    }

    private func clue(_ value: Int, done: Bool, size: CGFloat) -> some View {
        Text("\(value)")
            .font(.system(size: size * 0.46, weight: .heavy, design: .rounded))
            .foregroundStyle(done ? PZColor.success : (value == 0 ? PZColor.inkTertiary : PZColor.ink))
            .frame(width: size, height: size)
            .animation(PZAnim.reveal, value: done)
    }

    private func square(_ i: Int, size: CGFloat) -> some View {
        let kind = look(i)
        return ZStack {
            RoundedRectangle(cornerRadius: size * 0.2)
                .fill(fill(kind))
            switch kind {
            case .island:
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(Color(hex: 0xE8D9A8))
            case .target:
                Image(systemName: "scope")
                    .font(.system(size: size * 0.55, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: tint, radius: 4)
            case .water:
                Circle().stroke(.white.opacity(0.55), lineWidth: 1.5).frame(width: size * 0.34)
                Circle().fill(.white.opacity(0.55)).frame(width: size * 0.1)
            case .autoWater:
                Circle().fill(.white.opacity(0.25)).frame(width: size * 0.12)
            case .note:
                Image(systemName: "xmark").font(.system(size: size * 0.3, weight: .semibold)).foregroundStyle(.white.opacity(0.35))
            case .hit:
                Image(systemName: "flame.fill")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFD25A), Color(hex: 0xFF6A2B)], startPoint: .top, endPoint: .bottom))
            case .sunk:
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.4, weight: .black))
                    .foregroundStyle(.white.opacity(0.9))
            case .ghost:
                RoundedRectangle(cornerRadius: size * 0.2)
                    .strokeBorder(Color(hex: 0xE0533D), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            case .sea:
                EmptyView()
            }
        }
        .frame(width: size, height: size)
        .overlay {
            if kind == .target {
                RoundedRectangle(cornerRadius: size * 0.2).strokeBorder(tint, lineWidth: 2.5)
            }
        }
        .scaleEffect(kind == .hit || kind == .sunk ? 1 : (kind == .target ? 0.94 : 1))
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: kind)
        .contentShape(Rectangle())
        .onTapGesture { tap(i) }
        .onLongPressGesture(minimumDuration: 0.35) { toggleNote(i) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppLanguage.text("Fila \(FleetPuzzle.row(i) + 1), columna \(FleetPuzzle.col(i) + 1)",
                                             "Row \(FleetPuzzle.row(i) + 1), column \(FleetPuzzle.col(i) + 1)"))
        .accessibilityValue(accessibilityValue(kind))
        .accessibilityAddTraits(.isButton)
    }

    private func fill(_ kind: Look) -> AnyShapeStyle {
        switch kind {
        case .island: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x5E8F4E), Color(hex: 0x3F6B36)], startPoint: .top, endPoint: .bottom))
        case .hit: return AnyShapeStyle(Color(hex: 0x7A2E22))
        case .sunk: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xE0533D), Color(hex: 0xA7311F)], startPoint: .top, endPoint: .bottom))
        case .target: return AnyShapeStyle(tint.opacity(0.35))
        case .water, .autoWater: return AnyShapeStyle(Color(hex: 0x1C5878).opacity(0.55))
        default: return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2B6E93), Color(hex: 0x1D4F6E)], startPoint: .top, endPoint: .bottom))
        }
    }

    private func accessibilityValue(_ kind: Look) -> String {
        switch kind {
        case .island: return AppLanguage.text("isla", "island")
        case .target: return AppLanguage.text("objetivo", "target")
        case .water, .autoWater: return AppLanguage.text("agua", "water")
        case .note: return AppLanguage.text("marcada como agua", "noted as water")
        case .hit: return AppLanguage.text("tocado", "hit")
        case .sunk: return AppLanguage.text("hundido", "sunk")
        case .ghost: return AppLanguage.text("barco sin hundir", "ship not sunk")
        case .sea: return AppLanguage.text("sin disparar", "not fired at")
        }
    }

    // MARK: Disparar

    private var fireButton: some View {
        let ready = !targets.isEmpty && !firing && !finished
        return Button(action: fire) {
            Label(finished ? (session.won ? AppLanguage.text("Flota hundida", "Fleet sunk") : AppLanguage.text("Sin rondas", "Out of rounds"))
                  : AppLanguage.text("Disparar · \(targets.count)/\(FleetPuzzle.shotsPerRound)", "Fire · \(targets.count)/\(FleetPuzzle.shotsPerRound)"),
                  systemImage: "scope")
                .font(PZFont.action)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .pzVolume(ready ? tint : nil, radius: PZRadius.chip, glow: ready)
                .foregroundStyle(ready ? Color.white : PZColor.inkTertiary)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
    }

    private func tap(_ i: Int) {
        guard !finished, !firing, !puzzle.islands.contains(i), !session.shots.contains(i) else { return }
        if let k = targets.firstIndex(of: i) {
            targets.remove(at: k)
        } else if targets.count < FleetPuzzle.shotsPerRound {
            if visibleKnownWater.contains(i) {
                toast = PZToast(text: AppLanguage.text("Ahí solo hay agua: toca un barco hundido", "Only water there: it touches a sunk ship"), kind: .info)
                return
            }
            targets.append(i)
            notes.remove(i)
        } else {
            toast = PZToast(text: AppLanguage.text("Tres disparos por ronda", "Three shots per round"), kind: .info)
            PZHaptics.warning()
            return
        }
        PZHaptics.tick()
    }

    private func toggleNote(_ i: Int) {
        guard !finished, !puzzle.islands.contains(i), !session.shots.contains(i), !targets.contains(i) else { return }
        if notes.contains(i) { notes.remove(i) } else { notes.insert(i) }
        PZHaptics.tick()
        saveNotes()
    }

    private func fire() {
        let shots = targets
        let sunkBefore = Set(puzzle.ships.indices.filter(session.isSunk))
        guard session.fire(shots) else { return }
        targets = []
        hidden = Set(shots)
        firing = true
        progress.setFound(puzzle.id, session.encoded)
        Task { @MainActor in
            for shot in shots {
                try? await Task.sleep(for: .seconds(0.35))
                _ = withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { hidden.remove(shot) }
                if let s = puzzle.ship(at: shot) {
                    if session.isSunk(s), !sunkBefore.contains(s), isVisiblySunk(s) {
                        PZHaptics.success()
                        toast = PZToast(text: AppLanguage.text("¡Hundido! Barco de \(puzzle.ships[s].count)", "Sunk! \(puzzle.ships[s].count)-square ship"), kind: .success)
                    } else {
                        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                    }
                } else {
                    PZHaptics.tick()
                }
            }
            firing = false
            if session.over { finish() }
        }
    }

    // MARK: Fin y guardado

    private func finish() {
        guard !finished else { return }
        finished = true
        let won = session.won, shots = session.shots.count
        if won, progress.todaysPuzzleID(.fleet, language: .spanish) == puzzle.id {
            GameCenter.submit(shots, board: GameCenterBoards.daily(.fleet, language: .spanish))
        }
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        if won { PZHaptics.win() } else { PZHaptics.error() }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(won ? 0.6 : 1.2))
            result = PZResult(
                kind: .fleet,
                didWin: won,
                headline: won ? AppLanguage.text("¡Flota hundida!", "Fleet sunk!")
                              : AppLanguage.text("Se escapó la flota", "The fleet got away"),
                detail: won ? AppLanguage.text("Con \(shots) disparos en \(session.rounds.count) rondas. Lo mínimo son 8.",
                                               "With \(shots) shots in \(session.rounds.count) rounds. The minimum is 8.")
                            : AppLanguage.text("Hundiste \(session.sunkCount) de \(puzzle.ships.count). Los que quedaban, en rojo discontinuo.",
                                               "You sank \(session.sunkCount) of \(puzzle.ships.count). The rest are outlined in red."),
                metrics: [(AppLanguage.text("Disparos", "Shots"), "\(shots)"),
                          (AppLanguage.text("Rondas", "Rounds"), "\(session.rounds.count)/\(FleetPuzzle.rounds)")],
                shareText: won ? AppLanguage.text("Kuizzy Flotilla · flota hundida con \(shots) disparos", "Kuizzy Fleet · sunk with \(shots) shots")
                               : AppLanguage.text("Kuizzy Flotilla · se me escapó la flota", "Kuizzy Fleet · the fleet got away"))
        }
    }

    private func saveNotes() {
        progress.setFill(puzzle.id, Dictionary(uniqueKeysWithValues: notes.map { ("n\($0)", "w") }))
    }

    private func load() {
        session = FleetSession(puzzle: puzzle, saved: progress.found(puzzle.id))
        notes = Set(progress.fill(puzzle.id).keys.compactMap { $0.hasPrefix("n") ? Int($0.dropFirst()) : nil })
        #if DEBUG
        // Capturas: NR_FLEET_ROUNDS=n juega n rondas con el jugador automático; NR_FLEET_MARK=1 deja 2 objetivos marcados.
        let env = ProcessInfo.processInfo.environment
        if let n = env["NR_FLEET_ROUNDS"].flatMap(Int.init), session.rounds.isEmpty {
            for _ in 0..<n where !session.over {
                let sols = FleetSolver.solutions(islands: puzzle.islands, rowCounts: puzzle.rowCounts, colCounts: puzzle.colCounts,
                                                 hits: session.hits, water: session.knownWater, limit: 256)
                var freq = [Int](repeating: 0, count: 49)
                for s in sols { for i in s { freq[i] += 1 } }
                let next = (0..<49).filter { freq[$0] > 0 && !session.shots.contains($0) }.sorted { freq[$0] > freq[$1] }
                session.fire(Array(next.prefix(3)))
            }
        }
        if env["NR_FLEET_MARK"] != nil {
            targets = Array((0..<49).filter { !puzzle.islands.contains($0) && !session.shots.contains($0) && !session.knownWater.contains($0) }.suffix(2))
        }
        #endif
        if session.over { finished = true }
    }
}
#endif
