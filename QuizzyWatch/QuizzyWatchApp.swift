//
//  QuizzyWatchApp.swift — Quizzy Watch
//  Portada del reloj: Palabro, Anygram, Laberinto y Decoder, y los arcades (`WatchArcade`).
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

/// Arcades del reloj. Todos son solo de aquí salvo Flechazo y Laberinto (2026-12-22), que además son `PuzzleKind`.
enum WatchArcade: String, Hashable, CaseIterable {
    case jump, aliens, planes, bubbles, leaks, ink, safe, drift, turret, echo, arrows, maze

    var puzzleKind: PuzzleKind? {
        switch self { case .arrows: return .arrows; case .maze: return .maze; default: return nil }
    }
    /// El arcade gratis de hoy (rota cada día, el mismo para todos).
    static var freeToday: WatchArcade { allCases[FreeTier.freeArcadeIndex(day: PuzzleSeed.dayIndex(), count: allCases.count)] }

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
        case .echo: return WatchEcho.info.title
        case .arrows: return PuzzleKind.arrows.title
        case .maze: return PuzzleKind.maze.title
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
        case .echo: return WatchEcho.info.color
        case .arrows: return WTheme.color(.arrows)
        case .maze: return WTheme.color(.maze)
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
        case .echo: return AppLanguage.text("Repite la secuencia", "Repeat the sequence")
        case .arrows: return PuzzleKind.arrows.blurb
        case .maze: return PuzzleKind.maze.blurb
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
        case .echo: return AnyShapeStyle(WatchEcho.backdrop)
        case .aliens, .arrows, .maze: return AnyShapeStyle(color.gradient.opacity(0.35))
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
        case .echo: WatchEcho.drawIcon(in: &ctx, size: size)
        case .arrows, .maze:
            ctx.draw(Text(Image(systemName: puzzleKind!.symbol)).font(.system(size: 16, weight: .semibold)).foregroundColor(color), at: c)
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
    private(set) var language = AppLanguage.puzzles
    private var loadedDay: Int?

    /// Los de arriba de la lista; Flechazo y Laberinto van con los arcades.
    var dailies: [PuzzleKind] { offered.filter { !$0.isArcade } }
    var offered: [PuzzleKind] { Self.kinds.filter { PuzzleKind.offered(in: language).contains($0) } }

    /// Carga (o recarga si cambió el día/idioma) los diarios. Lo lento (Anygram) va en segundo plano.
    func refreshIfNeeded() {
        let day = PuzzleSeed.dayIndex()
        let lang = AppLanguage.puzzles
        guard loadedDay != day || lang != language else { return }
        loadedDay = day
        language = lang
        puzzles = [:]
        for kind in offered { loadDaily(kind, day: day) }
        AnygramPrefetch.ensureReady(language: lang, defaults: PuzzleProgress.shared.defaults)
    }

    private func loadDaily(_ kind: PuzzleKind, day: Int) {
        let lang = language
        let seed = PuzzleSeed.daily(kind: kind)
        let defaults = PuzzleProgress.shared.defaults
        switch kind {
        case .wordle:
            puzzles[kind] = .wordle(WordlePuzzle.daily(dayIndex: day))
        case .maze:
            puzzles[kind] = .maze(Self.watchMaze(seed: seed))
        case .decoder:
            puzzles[kind] = .decoder(DecoderGame.make(seed: seed, spanish: lang == .spanish))
        case .arrows:
            puzzles[kind] = .arrows(Self.watchArrows(seed: seed))
        case .sudoku:
            puzzles[kind] = .sudoku(Self.watchSudoku(seed: seed))
        case .anygram:
            // Solo si es de la semilla del reloj: hasta 2026-12-06 el reloj usaba la del iPhone.
            if case .anygram(let p)? = PuzzleSnapshotStore.load(kind: kind, language: lang, day: day, defaults: defaults),
               p.id.hasSuffix("-\(seed)") {
                puzzles[kind] = .anygram(p)
                return
            }
            generate(kind) { AnygramPuzzle.generate(seed: seed).map(WatchPuzzle.anygram) } store: { puzzle in
                // Igual que el iPhone: el diario se congela para que un cambio de listas no lo altere.
                if case .anygram(let p) = puzzle {
                    PuzzleSnapshotStore.save(.anygram(p), kind: kind, language: lang, day: day, defaults: defaults)
                }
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
            let puzzle = WordlePuzzle.generate(seed: seed, excluding: recent)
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
                generate(kind) { AnygramPuzzle.generate(seed: seed).map(WatchPuzzle.anygram) }
            }
        default:
            break
        }
    }

    private func generate(_ kind: PuzzleKind, _ make: @escaping @Sendable () -> WatchPuzzle?,
                          store: ((WatchPuzzle) -> Void)? = nil) {
        guard !preparing.contains(kind) else { return }
        preparing.insert(kind)
        Task {
            let box = await Task.detached(priority: .userInitiated) { WatchPuzzleBox(make()) }.value
            preparing.remove(kind)
            guard let puzzle = box.value else { return }
            store?(puzzle)
            puzzles[kind] = puzzle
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
    @AppStorage(WatchEcho.info.bestKey, store: PuzzleProgress.shared.defaults) private var echoBest = 0

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(hub.dailies) { kind in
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
                    case .echo: WatchEchoView()
                    case .arrows: WatchGameScreen(kind: .arrows)
                    case .maze: WatchGameScreen(kind: .maze)
                    }
                }
                .containerBackground(game.backdrop, for: .navigation)
            }
        }
        .onAppear {
            hub.refreshIfNeeded()
            #if DEBUG
            // Capturas en simulador sin tocar: QW_GAME=wordle|anygram|maze|decoder|arrows|jump|aliens|planes|bubbles|leaks|ink|safe|drift|turret|echo abre ese juego.
            if path.isEmpty, let raw = ProcessInfo.processInfo.environment["QW_GAME"] {
                if let game = WatchArcade(rawValue: raw) { path.append(game) }
                else if let kind = PuzzleKind(rawValue: raw), hub.offered.contains(kind) { path.append(kind) }
            }
            #endif
        }
        .onChange(of: phase) { _, new in if new == .active { hub.refreshIfNeeded() } }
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
    private var freeArcade: WatchArcade { .freeToday }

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
        case .echo: best = echoBest
        case .arrows: best = ArrowsRecord.best(watch: true)
        case .maze: best = 0   // va por tiempo: `arcadeSubtitle`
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
        if game == .maze, let time = progress.best(.maze) { return AppLanguage.text("Récord: \(wTime(Int(time)))", "Best: \(wTime(Int(time)))") }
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

    var body: some View {
        Group {
            if hub.preparing.contains(kind) || hub.puzzles[kind] == nil {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(AppLanguage.text("Preparando \(kind.title)…", "Preparing \(kind.title)…"))
                        .font(.footnote).foregroundStyle(WTheme.inkSecondary)
                }
            } else if let puzzle = hub.puzzles[kind] {
                content(puzzle).id(puzzle.id)
            }
        }
        .containerBackground(WTheme.color(kind).gradient.opacity(0.35), for: .navigation)
        .sheet(item: $passRequest) { WatchPassView(reason: $0.reason) }
    }

    @ViewBuilder private func content(_ puzzle: WatchPuzzle) -> some View {
        // «Jugar otro» es de pago (2026-11-30): sin pagar, sale la pantalla de venta.
        let another = {
            // Flechazo y Laberinto, sin límite el día que son el arcade gratis.
            if KuizzyPass.shared.unlocked || WatchArcade.freeToday.puzzleKind == kind { hub.playAnother(kind) }
            else {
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
