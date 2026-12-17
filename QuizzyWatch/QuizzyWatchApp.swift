//
//  QuizzyWatchApp.swift — Quizzy Watch
//  Portada del reloj: Palabro, Anygram, Laberinto y Decoder, más los juegos de acción que solo
//  existen aquí (`WatchArcade`: Brinco, Marcianitos y Escuadrón).
//  Trocitos se quitó del reloj el 2026-11-20 (20 fichas no caben: no era viable).
//  Desde 2026-12-06 los diarios del reloj tienen SEMILLA PROPIA (`PuzzleSeed.daily` con `device: .watch`,
//  que es lo que sale por defecto compilando para watchOS): el reto del reloj no repite el del iPhone.
//  El progreso es local al reloj (no se sincroniza con el iPhone).
//

import SwiftUI

@main
struct QuizzyWatchApp: App {
    @StateObject private var hub = WatchHub()
    var body: some Scene {
        WindowGroup {
            WatchHomeView().environmentObject(hub)
                .task { KuizzyPass.shared.start(); GameCenter.start() }
        }
    }
}

/// Juegos que solo existen en el reloj (no son `PuzzleKind`: el iPhone no los conoce).
enum WatchArcade: String, Hashable, CaseIterable {
    case jump, aliens, planes, bubbles, leaks, ink, safe, drift, turret

    var title: String {
        switch self {
        case .jump: return WatchJump.title
        case .aliens: return WatchAliens.info.title
        case .planes: return WatchPlanes.info.title
        case .bubbles: return WatchBubbles.info.title
        case .leaks: return WatchLeaks.info.title
        case .ink: return WatchInk.info.title
        case .safe: return WatchSafe.info.title
        case .drift: return WatchDrift.info.title
        case .turret: return WatchTurret.info.title
        }
    }
    var color: Color {
        switch self {
        case .jump: return WatchJump.color
        case .aliens: return WatchAliens.info.color
        case .planes: return WatchPlanes.info.color
        case .bubbles: return WatchBubbles.info.color
        case .leaks: return WatchLeaks.info.color
        case .ink: return WatchInk.info.color
        case .safe: return WatchSafe.info.color
        case .drift: return WatchDrift.info.color
        case .turret: return WatchTurret.info.color
        }
    }
    var bestKey: String {
        switch self {
        case .jump: return WatchJump.bestKey
        case .aliens: return WatchAliens.info.bestKey
        case .planes: return WatchPlanes.info.bestKey
        case .bubbles: return WatchBubbles.info.bestKey
        case .leaks: return WatchLeaks.info.bestKey
        case .ink: return WatchInk.info.bestKey
        case .safe: return WatchSafe.info.bestKey
        case .drift: return WatchDrift.info.bestKey
        case .turret: return WatchTurret.info.bestKey
        }
    }
    var blurb: String {
        switch self {
        case .jump: return AppLanguage.text("Salta con la Corona", "Jump with the Crown")
        case .aliens: return AppLanguage.text("Defiende con la Corona", "Defend with the Crown")
        case .planes: return AppLanguage.text("Pilota con la Corona", "Fly with the Crown")
        case .bubbles: return AppLanguage.text("Explota pompas con la Corona", "Pop bubbles with the Crown")
        case .leaks: return AppLanguage.text("Recoge gotas con la Corona", "Catch drops with the Crown")
        case .ink: return AppLanguage.text("Apunta, carga y suelta", "Aim, charge and release")
        case .safe: return AppLanguage.text("Abre cajas a tacto", "Crack safes by feel")
        case .drift: return AppLanguage.text("Conduce con la Corona", "Steer with the Crown")
        case .turret: return AppLanguage.text("Apunta el cañón con la Corona", "Aim the cannon with the Crown")
        }
    }
    /// Fondo de la pantalla del juego. En Escuadrón y Brinco es un color liso de mar, para que la
    /// franja de la hora no corte el dibujo.
    var backdrop: AnyShapeStyle {
        switch self {
        case .planes: return AnyShapeStyle(WatchPlanes.band)
        case .jump: return AnyShapeStyle(Color(hex: 0x0E3A4F))    // fondo del mar: el pulpo rosa destaca
        case .drift: return AnyShapeStyle(WatchDrift.grass)       // hierba lisa: la franja de la hora no corta
        // Colores lisos iguales al borde superior del dibujo de cada juego.
        case .leaks: return AnyShapeStyle(WatchLeaks.wallTop)
        case .ink: return AnyShapeStyle(WatchInk.shallow)
        case .safe: return AnyShapeStyle(WatchSafe.steelTop)
        case .bubbles: return AnyShapeStyle(WatchBubbles.skyTop)
        case .turret: return AnyShapeStyle(WatchTurret.skyTop)
        case .aliens: return AnyShapeStyle(color.gradient.opacity(0.35))
        }
    }
    /// Icono de la portada: el protagonista de cada juego, dibujado.
    func drawIcon(in ctx: inout GraphicsContext, size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        switch self {
        case .jump: Octopus.draw(in: &ctx, feet: CGPoint(x: c.x, y: size.height - 1), size: size.height * 0.84)
        case .aliens: WatchAliens.drawAlien(in: &ctx, at: CGPoint(x: c.x, y: c.y + 2), size: size.height * 0.8, kind: 3, phase: 0)
        case .planes: WatchPlanes.drawPlane(in: &ctx, at: c, size: size.height * 0.9, body: Color(hex: 0xF2C14E), wing: Color(hex: 0xD99E2B))
        case .bubbles: WatchBubbles.drawBubble(in: &ctx, at: c, radius: size.height * 0.42, tier: 0)
        case .leaks: WatchLeaks.drawDrop(in: &ctx, at: CGPoint(x: c.x, y: c.y + 2), size: size.height * 0.42)
        case .ink: WatchInk.drawBlob(in: &ctx, at: c, radius: size.height * 0.36)
        case .safe: WatchSafe.drawDial(in: &ctx, center: c, radius: size.height * 0.46, pos: 0, detail: false)
        case .drift: WatchDrift.drawCar(in: &ctx, at: c, size: size.height * 0.92, angle: 0.3, body: Color(hex: 0xF0766B))
        case .turret: WatchTurret.drawTurret(in: &ctx, base: CGPoint(x: c.x, y: size.height - 3), scale: size.height / 34, angle: 0.5)
        }
    }
}

/// Partida en juego de cada tipo.
enum WatchPuzzle: Identifiable {
    case wordle(WordlePuzzle)
    case anygram(AnygramPuzzle)
    case maze(MazePuzzle)
    case decoder(DecoderGame)
    case arrows(ArrowPuzzle)
    case sudoku(SudokuPuzzle)

    var id: String {
        switch self {
        case .wordle(let p): return p.id
        case .anygram(let p): return p.id
        case .maze(let p): return p.id
        case .decoder(let g): return g.id
        case .arrows(let p): return p.id
        case .sudoku(let p): return p.id
        }
    }
}

@MainActor
final class WatchHub: ObservableObject {
    static let kinds: [PuzzleKind] = [.wordle, .anygram, .maze, .decoder, .arrows, .sudoku]

    @Published private(set) var puzzles: [PuzzleKind: WatchPuzzle] = [:]
    @Published private(set) var preparing: Set<PuzzleKind> = []
    private(set) var language = AppLanguage.current
    private var loadedKey: DailyKey?
    private var jobs: [PuzzleKind: Task<Void, Never>] = [:]

    var offered: [PuzzleKind] { Self.kinds.filter { PuzzleKind.offered(in: language).contains($0) } }

    /// Carga (o recarga si cambió el día/idioma) los diarios. Lo lento (Anygram) va en segundo plano.
    func refreshIfNeeded() {
        let date = Date()
        let key = DailyKey(date: date)
        guard loadedKey != key else { return }
        resetJobs(for: key)
        let lang = key.language
        language = lang
        puzzles = [:]
        for kind in offered { loadDaily(kind, day: key.day, date: date) }
        AnygramPrefetch.ensureReady(language: lang, defaults: PuzzleProgress.shared.defaults)
    }

    private func loadDaily(_ kind: PuzzleKind, day: Int, date: Date) {
        let lang = language
        let seed = PuzzleSeed.daily(kind: kind, date: date)
        let defaults = PuzzleProgress.shared.defaults
        switch kind {
        case .wordle:
            puzzles[kind] = .wordle(WordlePuzzle.daily(dayIndex: day, language: lang))
        case .maze:
            puzzles[kind] = .maze(Self.watchMaze(seed: seed))
        case .decoder:
            puzzles[kind] = .decoder(DecoderGame.make(seed: seed, spanish: lang == .spanish))
        case .arrows:
            puzzles[kind] = .arrows(Self.watchArrows(seed: seed))
        case .sudoku:
            puzzles[kind] = .sudoku(Self.watchSudoku(seed: seed))
        case .anygram:
            // Preserve a frozen board even if it predates the watch-specific seed.
            if case .anygram(let p)? = PuzzleSnapshotStore.load(kind: kind, language: lang, day: day, defaults: defaults) {
                puzzles[kind] = .anygram(p)
                return
            }
            generate(kind) { AnygramPuzzle.generate(seed: seed, language: lang).map(WatchPuzzle.anygram) } store: { puzzle in
                // Igual que el iPhone: el diario se congela para que un cambio de listas no lo altere.
                if case .anygram(let p) = puzzle {
                    let grid = PuzzleSnapshotStore.save(.anygram(p), kind: kind, language: lang, day: day, defaults: defaults)
                    if case .anygram(let saved) = grid { return .anygram(saved) }
                }
                return puzzle
            }
        default:
            break
        }
    }

    /// Partida nueva aleatoria del mismo tipo ("Jugar otro").
    func playAnother(_ kind: PuzzleKind) {
        let lang = language
        let seed = PuzzleSeed.random()
        switch kind {
        case .wordle:
            let recent = Set(PuzzleProgress.shared.recentWordleAnswers(language: lang))
            let puzzle = WordlePuzzle.generate(seed: seed, excluding: recent, language: lang)
            PuzzleProgress.shared.rememberWordleAnswer(puzzle.answer, language: lang)
            puzzles[kind] = .wordle(puzzle)
        case .maze:
            puzzles[kind] = .maze(Self.watchMaze(seed: seed))
        case .decoder:
            puzzles[kind] = .decoder(DecoderGame.make(seed: seed, spanish: lang == .spanish))
        case .arrows:
            puzzles[kind] = .arrows(Self.watchArrows(seed: seed))
        case .sudoku:
            puzzles[kind] = .sudoku(Self.watchSudoku(seed: seed))
        case .anygram:
            if let ready = AnygramPrefetch.take(language: lang, defaults: PuzzleProgress.shared.defaults) {
                puzzles[kind] = .anygram(ready)
                AnygramPrefetch.ensureReady(language: lang, defaults: PuzzleProgress.shared.defaults)
            } else {
                generate(kind) { AnygramPuzzle.generate(seed: seed, language: lang).map(WatchPuzzle.anygram) }
            }
        default:
            break
        }
    }

    private func resetJobs(for key: DailyKey) {
        for task in jobs.values { task.cancel() }
        jobs.removeAll()
        preparing.removeAll()
        loadedKey = key
    }

    private func generate(_ kind: PuzzleKind, _ make: @escaping @Sendable () -> WatchPuzzle?,
                          store: ((WatchPuzzle) -> WatchPuzzle)? = nil) {
        guard let key = loadedKey, jobs[kind] == nil else { return }
        preparing.insert(kind)
        jobs[kind] = Task {
            let box = await Task.detached(priority: .userInitiated) { WatchPuzzleBox(make()) }.value
            guard !Task.isCancelled, loadedKey == key else { return }
            jobs[kind] = nil
            preparing.remove(kind)
            guard key == DailyKey() else {
                refreshIfNeeded()
                return
            }
            guard let puzzle = box.value else { return }
            puzzles[kind] = store?(puzzle) ?? puzzle
        }
    }

    /// Laberinto del reloj: 8×10 (el del iPhone es 12×16, ilegible en la muñeca). Id propio («w-»)
    /// para no confundirse nunca con el del iPhone.
    /// Flechazo del reloj: partida sin fin de 4×4 a 6×6 (6×7 dejaba casillas de 20 pt). Esto es su nivel 1; id propio («w-»).
    static func watchArrows(seed: UInt64) -> ArrowPuzzle {
        ArrowsEndless.board(level: 1, seed: seed, watch: true)
    }

    /// Sudoku del reloj (2026-12-06): 4×4 del 1 al 4; id propio («w-sudoku-»).
    static func watchSudoku(seed: UInt64) -> SudokuPuzzle {
        SudokuPuzzle.make(seed: seed, level: .mini, idPrefix: "w-sudoku")
    }

    static func watchMaze(seed: UInt64) -> MazePuzzle {
        let m = MazePuzzle.generate(seed: seed, cols: 8, rows: 10)
        return MazePuzzle(id: "w-" + m.id, walls: m.walls, cols: m.cols, rows: m.rows,
                          entranceCol: m.entranceCol, exitCol: m.exitCol)
    }
}

/// `WatchPuzzle` lleva tipos Sendable; la caja solo sirve para cruzar del hilo de generación al principal.
private struct WatchPuzzleBox: @unchecked Sendable {
    let value: WatchPuzzle?
    init(_ value: WatchPuzzle?) { self.value = value }
}

struct WatchHomeView: View {
    @EnvironmentObject private var hub: WatchHub
    @ObservedObject private var progress = PuzzleProgress.shared
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @State private var path = NavigationPath()
    /// Kuizzy completo (2026-11-30): un arcade gratis al día; los demás, con candado.
    @ObservedObject private var pass = KuizzyPass.shared
    @State private var passRequest: WatchPassRequest?
    @AppStorage(WatchJump.bestKey, store: PuzzleProgress.shared.defaults) private var jumpBest = 0
    @AppStorage(WatchAliens.info.bestKey, store: PuzzleProgress.shared.defaults) private var aliensBest = 0
    @AppStorage(WatchPlanes.info.bestKey, store: PuzzleProgress.shared.defaults) private var planesBest = 0
    @AppStorage(WatchBubbles.info.bestKey, store: PuzzleProgress.shared.defaults) private var bubblesBest = 0
    @AppStorage(WatchLeaks.info.bestKey, store: PuzzleProgress.shared.defaults) private var leaksBest = 0
    @AppStorage(WatchInk.info.bestKey, store: PuzzleProgress.shared.defaults) private var inkBest = 0
    @AppStorage(WatchSafe.info.bestKey, store: PuzzleProgress.shared.defaults) private var safeBest = 0
    @AppStorage(WatchDrift.info.bestKey, store: PuzzleProgress.shared.defaults) private var driftBest = 0
    @AppStorage(WatchTurret.info.bestKey, store: PuzzleProgress.shared.defaults) private var turretBest = 0

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(hub.offered) { kind in
                    NavigationLink(value: kind) { row(kind) }
                        .listRowBackground(WTheme.surface.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
                }
                ForEach(arcades, id: \.self) { game in
                    Group {
                        if arcadeLocked(game) {
                            Button {
                                passRequest = WatchPassRequest(reason: AppLanguage.text(
                                    "Hoy el arcade gratis es \(freeArcade.title). Con Kuizzy completo, todos cuando quieras.",
                                    "Today's free arcade is \(freeArcade.title). Kuizzy Complete unlocks them all."))
                            } label: { arcadeRow(game) }
                        } else {
                            NavigationLink(value: game) { arcadeRow(game) }
                        }
                    }
                    .listRowBackground(WTheme.surface.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
                }
            }
            .sheet(item: $passRequest) { WatchPassView(reason: $0.reason) }
            .navigationTitle("Kuizzy")
            .navigationDestination(for: PuzzleKind.self) { kind in
                WatchGameScreen(kind: kind)
            }
            .navigationDestination(for: WatchArcade.self) { game in
                Group {
                    switch game {
                    case .jump: WatchJumpView()
                    case .aliens: WatchAliensView()
                    case .planes: WatchPlanesView()
                    case .bubbles: WatchBubblesView()
                    case .leaks: WatchLeaksView()
                    case .ink: WatchInkView()
                    case .safe: WatchSafeView()
                    case .drift: WatchDriftView()
                    case .turret: WatchTurretView()
                    }
                }
                .containerBackground(game.backdrop, for: .navigation)
            }
        }
        .onAppear {
            hub.refreshIfNeeded()
            #if DEBUG
            // Capturas en simulador sin tocar: QW_GAME=wordle|anygram|maze|decoder|arrows|jump|aliens|planes|bubbles|leaks|ink|safe|drift|turret abre ese juego.
            if path.isEmpty, let raw = ProcessInfo.processInfo.environment["QW_GAME"] {
                if let game = WatchArcade(rawValue: raw) { path.append(game) }
                else if let kind = PuzzleKind(rawValue: raw), hub.offered.contains(kind) { path.append(kind) }
            }
            #endif
        }
        .onChange(of: locale.identifier + languageSelection) { hub.refreshIfNeeded() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in hub.refreshIfNeeded() }
        .onChange(of: phase) { _, new in
            if new == .active {
                hub.refreshIfNeeded()
                GameCenter.retry()
            }
        }
    }

    private func row(_ kind: PuzzleKind) -> some View {
        let puzzle = hub.puzzles[kind]
        let done = puzzle.map { progress.isDone($0.id) } ?? false
        return HStack(spacing: 8) {
            Image(systemName: kind.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WTheme.color(kind))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(kind.title).font(.system(.body, design: .rounded).weight(.semibold))
                Text(status(kind, puzzle: puzzle, done: done))
                    .font(.caption2)
                    .foregroundStyle(done ? WTheme.success : WTheme.inkSecondary)
            }
            Spacer(minLength: 0)
            if done { Image(systemName: "checkmark.circle.fill").foregroundStyle(WTheme.success) }
        }
        .padding(.vertical, 2)
    }

    /// El arcade gratis de hoy (rota cada día, el mismo para todos).
    private var freeArcade: WatchArcade {
        WatchArcade.allCases[FreeTier.freeArcadeIndex(day: PuzzleSeed.dayIndex(), count: WatchArcade.allCases.count)]
    }

    /// Sin pagar, el gratis de hoy va primero.
    private var arcades: [WatchArcade] {
        pass.unlocked ? WatchArcade.allCases : [freeArcade] + WatchArcade.allCases.filter { $0 != freeArcade }
    }

    private func arcadeLocked(_ game: WatchArcade) -> Bool { !pass.unlocked && game != freeArcade }

    private func arcadeRow(_ game: WatchArcade) -> some View {
        let best: Int
        switch game {
        case .jump: best = jumpBest
        case .aliens: best = aliensBest
        case .planes: best = planesBest
        case .bubbles: best = bubblesBest
        case .leaks: best = leaksBest
        case .ink: best = inkBest
        case .safe: best = safeBest
        case .drift: best = driftBest
        case .turret: best = turretBest
        }
        return HStack(spacing: 8) {
            Canvas { ctx, size in game.drawIcon(in: &ctx, size: size) }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(game.title).font(.system(.body, design: .rounded).weight(.semibold))
                Text(arcadeSubtitle(game, best: best))
                    .font(.caption2).foregroundStyle(WTheme.inkSecondary)
            }
            Spacer(minLength: 0)
            if arcadeLocked(game) {
                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(WTheme.inkSecondary)
            }
        }
        .opacity(arcadeLocked(game) ? 0.7 : 1)
        .padding(.vertical, 2)
    }

    private func arcadeSubtitle(_ game: WatchArcade, best: Int) -> String {
        if !pass.unlocked, game == freeArcade { return AppLanguage.text("Gratis hoy", "Free today") }
        return best > 0 ? AppLanguage.text("Récord: \(best)", "Best: \(best)") : game.blurb
    }

    private func status(_ kind: PuzzleKind, puzzle: WatchPuzzle?, done: Bool) -> String {
        if puzzle == nil { return AppLanguage.text("Preparando…", "Preparing…") }
        if done { return AppLanguage.text("Hecho", "Done") }
        let spent = progress.elapsed(puzzle!.id)
        return spent > 5 ? AppLanguage.text("En curso · \(wTime(spent))", "In progress · \(wTime(spent))") : kind.blurb
    }
}

/// Pantalla de un juego: espera a que esté listo y pinta la vista del tipo.
struct WatchGameScreen: View {
    let kind: PuzzleKind
    @EnvironmentObject private var hub: WatchHub
    @State private var passRequest: WatchPassRequest?
    @State private var playing: WatchPuzzle?

    var body: some View {
        Group {
            if let puzzle = playing ?? (hub.preparing.contains(kind) ? nil : hub.puzzles[kind]) {
                content(puzzle).id(puzzle.id).onAppear { playing = puzzle }
            } else {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(AppLanguage.text("Preparando \(kind.title)…", "Preparing \(kind.title)…"))
                        .font(.footnote).foregroundStyle(WTheme.inkSecondary)
                }
            }
        }
        .containerBackground(WTheme.color(kind).gradient.opacity(0.35), for: .navigation)
        .sheet(item: $passRequest) { WatchPassView(reason: $0.reason) }
    }

    @ViewBuilder private func content(_ puzzle: WatchPuzzle) -> some View {
        // «Jugar otro» es de pago (2026-11-30): sin pagar, sale la pantalla de venta.
        let another = {
            if KuizzyPass.shared.unlocked {
                playing = nil
                hub.playAnother(kind)
            } else {
                passRequest = WatchPassRequest(reason: AppLanguage.text(
                    "El \(kind.title) de hoy es gratis. Para jugar otro, Kuizzy completo.",
                    "Today's \(kind.title) is free. Play another with Kuizzy Complete."))
            }
        }
        switch puzzle {
        case .wordle(let p): WatchPalabroView(puzzle: p, onAnother: another)
        case .anygram(let p): WatchAnygramView(puzzle: p, onAnother: another)
        case .maze(let p): WatchMazeView(puzzle: p, onAnother: another)
        case .decoder(let g): WatchDecoderView(seedGame: g, onAnother: another)
        case .arrows(let p): WatchArrowsView(puzzle: p, onAnother: another)
        case .sudoku(let p): WatchSudokuView(puzzle: p, onAnother: another)
        }
    }
}
