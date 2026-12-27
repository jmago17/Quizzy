#if os(iOS)
//
//  PuzzlesScreen.swift — News Raider
//  Daily and on-device procedurally generated games.
//

import SwiftUI

enum PZ {
    // Editorial accents: desaturated, print-like. Used for icons, hairlines
    // and 8% washes rather than full-bleed fills.
    static let quartiles   = Color(light: "C0392B", dark: "D9604F")
    static let wordsearch  = Color(light: "2F5D50", dark: "4C8877")
    static let crossword   = Color(light: "2C4A7C", dark: "5C82C0")
    static let maze        = Color(light: "4A3F7A", dark: "8377C0")
    static let wordle      = Color(light: "6E7B3F", dark: "9BAA63")
    static let trivia      = Color(light: "B26A1F", dark: "D3913F")
    static let numbers     = Color(light: "1F5F73", dark: "4E93A8")
    static let anygram     = Color(light: "17847F", dark: "3FD3C6")
    static let hashtag     = Color(light: "A05A18", dark: "D79950")
    static let murdle      = Color(light: "7A2628", dark: "CB6468")
    static let murdoku     = Color(light: "5E3348", dark: "B77A98")
    static let minicross   = Color(light: "1F5F73", dark: "6FB3C7")
    static let ladder      = Color(light: "6B4C2A", dark: "B08A5A")
    static let decoder     = Color(light: "7A3B1E", dark: "D18A5E")
    static let arrows      = Color(light: "8A2F5B", dark: "E07AA8")
    static let sudoku      = Color(light: "2E6B8F", dark: "6FB7E8")

    // MARK: Puzzle grid
    //
    // A crossword is ink on paper: dark blocks, light playable squares. These
    // deliberately do NOT flip with the colour scheme. Using `Color.primary`
    // inverted the grid in dark mode — blocks went white and playable cells
    // black — so the puzzle read as a photographic negative of itself. Dark
    // mode instead gets a softer paper and dimmer ink, keeping the contrast
    // direction intact while staying easy on the eye.
    static let gridCell       = Color(light: "FBFAF7", dark: "DDE3EE")
    static let gridBlock      = Color(light: "23252B", dark: "0C0F17")
    static let gridInk        = Color(light: "1A1C20", dark: "1A1C20")
    /// A letter confirmed correct: it can no longer be edited, so it is shown
    /// settled rather than merely highlighted.
    static let gridLocked     = Color(light: "E4EDDF", dark: "BFCFB6")
    static let gridLockedInk  = Color(light: "2F5233", dark: "24422A")

    static func color(_ k: PuzzleKind) -> Color {
        switch k {
        case .quartiles:  return quartiles
        case .wordsearch: return wordsearch
        case .crossword:  return crossword
        case .maze:       return maze
        case .wordle:     return wordle
        case .trivia:     return trivia
        case .numbers:    return numbers
        case .anygram:    return anygram
        case .hashtag, .fleet: return hashtag   // Flotilla hereda el color de Hashtag (2026-12-20)
        case .murdle:     return murdle
        case .murdoku:    return murdoku
        case .minicross:  return minicross
        case .ladder:     return ladder
        case .decoder:    return decoder
        case .arrows:     return arrows
        case .sudoku:     return sudoku
        }
    }
}


func pzHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
    UIImpactFeedbackGenerator(style: style).impactOccurred()
}

struct PuzzlesScreen: View {
    var onExit: (() -> Void)? = nil
    /// Same LiquidCollectionsBar as Portada, supplied by the host.
    var topBar: AnyView? = nil
    /// Quizzy: control extra del anfitrión junto al menú del encabezado (ajustes).
    var headerAccessory: AnyView? = nil
    private let fallback = PuzzleLoader.load()
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @Environment(\.locale) private var interfaceLocale
    @Environment(\.horizontalSizeClass) private var hubSizeClass
    @State private var cachedGames: [PuzzleLanguage: [PuzzleKind: AnyPuzzle]] = [:]
    @State private var generationToken = UUID()
    @State private var generationLanguage = AppLanguage.puzzles
    @ObservedObject private var progress = PuzzleProgress.shared
    /// «Kuizzy completo» (2026-11-30): candados y pantalla de venta.
    @ObservedObject private var pass = KuizzyPass.shared
    @State private var paywall: PaywallRequest?
    /// Clasificaciones sin Game Center disponible (2026-12-14: el trofeo pasa de Ajustes a la portada).
    @State private var gameCenterOff = false
    @State private var generated: [PuzzleKind: AnyPuzzle] = [:]
    @State private var generating = Set<PuzzleKind>()
    /// "Jugar otro" pedido desde la hoja de resultado y aún generándose: se muestra un aviso
    /// encima de la partida terminada. Sin él, la partida vieja seguía en pantalla sin ninguna
    /// señal durante la generación (8 s en Debug, simulador) y parecía que el botón no hacía nada.
    @State private var preparingKind: PuzzleKind?
    @State private var error: String?
    @State private var route: AnyPuzzle?
    /// Sube cuando otro aparato cambia la partida abierta: la pantalla se rehace con lo nuevo.
    @State private var cloudRevision = 0
    @State private var completedResult: PZResult?
    /// Arcade (Escuadrón y, desde 2026-12-06, Marcianitos): no son puzzles diarios, así que no pasan por `route`/`AnyPuzzle`.
    @State private var arcadeOpen = false
    @State private var arcadeGame = PhoneArcade.planes
    /// Nivel del próximo «Otro sudoku» (Fácil, Medio o Rápido).
    @State private var sudokuNext: SudokuLevel = .medium
    @State private var murdokuNext: MurdokuPuzzle.Level = .daily
    @State private var wordSearchNext: WordSearchSize = .medium
    @AppStorage(Squadron.bestKey, store: PuzzleProgress.shared.defaults) private var squadronBest = 0
    @AppStorage(PhoneAliens.bestKey, store: PuzzleProgress.shared.defaults) private var aliensBest = 0
    @AppStorage(PhoneLeaks.bestKey, store: PuzzleProgress.shared.defaults) private var leaksBest = 0
    @AppStorage(PhoneEcho.bestKey, store: PuzzleProgress.shared.defaults) private var echoBest = 0

    private var offered: [PuzzleKind] { PuzzleKind.offered(in: AppLanguage.puzzles) }
    /// Sin Flechazo ni Laberinto, que están en Arcade.
    private var dailies: [PuzzleKind] { offered.filter { !$0.isArcade } }
    private var featured: PuzzleKind { progress.firstPending ?? dailies.first ?? .wordsearch }
    private var others: [PuzzleKind] { dailies.filter { $0 != featured } }

    var body: some View {
        PZBarAxisReader { screen(columnBar: $0) }
            .onReceive(CloudSync.shared.changes) { reload($0) }
            .onChange(of: route) { cloudRouteChanged() }
    }

    /// Decoder escribe al desaparecer: al cerrar una partida se sincroniza cuando ya se ha ido.
    private func cloudRouteChanged() {
        if case .r? = route { CloudSync.shared.decoderOpen = true; return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            if case .r? = route { return }
            CloudSync.shared.decoderOpen = false
            CloudSync.shared.sync()
        }
    }

    /// `columnBar`: barra del sistema en vertical (exterior del Duo). Desde 2026-12-14 (Josu: «mueve eso
    /// ahí»), en la raíz de pestaña la cabecera (Juegos, ajustes y nuevos puzzles) pasa a la columna.
    private func screen(columnBar: Bool) -> some View {
        let _ = languageSelection
        let headerInColumn = isTabRoot && columnBar
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: PZSpace.lg) {
                if isTabRoot && !headerInColumn { tabHeader }
                progressHeader
                if let topBar {
                    topBar
                }
                if let item = puzzle(featured) {
                    Button { open(item, kind: featured) } label: {
                        PZFeaturedCard(kind: featured,
                                       subtitle: item.subtitle,
                                       state: progress.state(featured),
                                       generating: generating.contains(featured))
                    }
                    .buttonStyle(.plain)
                    .contextMenu { cardMenu(featured, item) }
                }
                Text(AppLanguage.text("Todos los puzzles", "All puzzles"))
                    .font(PZFont.section)
                    .foregroundStyle(PZColor.ink)
                    .padding(.top, PZSpace.lg)
                LazyVGrid(columns: hubColumns, spacing: PZSpace.md) {
                    ForEach(others, id: \.self) { kind in
                        if let item = puzzle(kind) {
                            Button { open(item, kind: kind) } label: {
                                PZGameCard(kind: kind,
                                           subtitle: rowSubtitle(kind, item),
                                           state: progress.state(kind),
                                           generating: generating.contains(kind))
                            }
                            .buttonStyle(.plain)
                            .contextMenu { cardMenu(kind, item) }
                        }
                    }
                }

                Text("Arcade")
                    .font(PZFont.section)
                    .foregroundStyle(PZColor.ink)
                    .padding(.top, PZSpace.lg)
                LazyVGrid(columns: hubColumns, spacing: PZSpace.md) {
                    ForEach(arcadeOrder, id: \.self) { game in
                        Button { openArcade(game) } label: {
                            PZArcadeCard(title: game.title, symbol: game.symbol, color: game.color, art: PZCardStyle.art(game.rawValue),
                                         subtitle: arcadeSubtitle(game), locked: arcadeLocked(game))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if !arcadeLocked(game), let kind = game.puzzleKind, let item = puzzle(kind) { cardMenu(kind, item) }
                        }
                    }
                }

                Text(AppLanguage.text("Cada partida se genera en este dispositivo. El puzzle diario se reproduce con la fecha, así que es el mismo en tu iPhone y tu iPad; el Apple Watch tiene sus propios diarios.", "Each game is generated on this device. Daily puzzles use the date and language, so they match on your iPhone and iPad; Apple Watch has its own dailies."))
                    .font(PZFont.caption)
                    .foregroundStyle(PZColor.inkSecondary)
                    .padding(.top, PZSpace.sm)
                    .padding(.bottom, PZSpace.xxl)
                #if DEBUG
                if progress.debugDayOffset != 0 {
                    Label("\(AppLanguage.text("Día simulado", "Simulated day")): \(progress.debugDayOffset > 0 ? "+" : "")\(progress.debugDayOffset) · \(PuzzleSeed.effectiveDate().formatted(.dateTime.day().month().year().locale(AppLanguage.current.locale)))",
                          systemImage: "hammer.fill")
                        .font(PZFont.caption)
                        .foregroundStyle(PZColor.warning)
                        .padding(.bottom, PZSpace.xxl)
                }
                #endif
            }
            .padding(.horizontal, PZSpace.screenH)
            .padding(.bottom, 96)
        }
        .background(LiquidCanvasBackground())
        .navigationDestination(item: $route) { destination($0) }
        .navigationDestination(isPresented: $arcadeOpen) {
            switch arcadeGame {
            case .planes: SquadronGame()
            case .aliens: AliensGame()
            case .leaks: LeaksGame()
            case .echo: EchoGame()
            case .arrows, .maze: EmptyView()   // van por `route`, como los demás puzzles
            }
        }
        .pzGameTitle(AppLanguage.text("Juegos", "Games"), onlyInColumn: false)
        // Raíz de pestaña (iPhone Tabs): sin barra; el encabezado serif sube a la zona segura.
        // Con la barra en vertical sí hay barra: es la columna, donde va la cabecera.
        .toolbar(isTabRoot && !headerInColumn ? .hidden : .visible, for: .navigationBar)
        .toolbar {
            if headerInColumn {
                ToolbarItem(placement: .topBarTrailing) { leaderboardButton.tint(PZColor.ink) }
                ToolbarItem(placement: .topBarTrailing) {
                    if let headerAccessory { headerAccessory.tint(PZColor.ink) }
                }
                ToolbarItem(placement: .topBarTrailing) { generateMenu.tint(PZColor.ink) }
            }
            ToolbarItem(placement: .topBarLeading) {
                if let onExit {
                    Button(AppLanguage.text("Portada", "Home"), systemImage: "chevron.left", action: onExit)
                        .accessibilityLabel(AppLanguage.text("Salir de Juegos y volver a Portada", "Leave Games and return Home"))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if !isTabRoot { generateMenu }
            }
        }
        .sheet(item: $completedResult) { PZResultSheet(result: $0) }
        .sheet(item: $paywall) { KuizzyPaywall(reason: $0.reason) }
        .alert("Game Center", isPresented: $gameCenterOff) {
            Button(AppLanguage.text("Aceptar", "OK"), role: .cancel) {}
        } message: {
            Text(AppLanguage.text("Inicia sesión en Game Center en la app Ajustes del iPhone.", "Sign in to Game Center in the iPhone Settings app."))
        }
        .onReceive(NotificationCenter.default.publisher(for: .pzNewSameGame)) { note in
            guard let rawValue = note.object as? String,
                  let kind = PuzzleKind(rawValue: rawValue),
                  offered.contains(kind) else { return }
            // Sin pasar por el menú: la ruta pasa directamente a la partida nueva cuando está lista.
            // Sudoku: otro del mismo nivel (si era el diario difícil, uno medio: difícil no se ofrece suelto).
            if kind == .sudoku, case .s(let p)? = route { sudokuNext = SudokuGame.choices.contains(p.level) ? p.level : .medium }
            // Sabueso: otro del mismo nivel.
            if kind == .murdoku, case .k(let p)? = route { murdokuNext = p.level }
            if kind == .wordsearch, case .w(let p)? = route { wordSearchNext = .of(side: p.size) }
            newPuzzle(kind, openWhenReady: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pzNewMurdoku)) { note in
            guard let raw = note.object as? String, let level = MurdokuPuzzle.Level(rawValue: raw), offered.contains(.murdoku) else { return }
            murdokuNext = level
            newPuzzle(.murdoku, openWhenReady: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pzNewWordSearch)) { note in
            guard let raw = note.object as? String, let size = WordSearchSize(rawValue: raw), offered.contains(.wordsearch) else { return }
            wordSearchNext = size
            newPuzzle(.wordsearch, openWhenReady: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pzNewSudoku)) { note in
            guard let raw = note.object as? String, let level = SudokuLevel(rawValue: raw), offered.contains(.sudoku) else { return }
            sudokuNext = level
            newPuzzle(.sudoku, openWhenReady: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pzOpenNextGame)) { note in
            guard let rawValue = note.object as? String,
                  let kind = PuzzleKind(rawValue: rawValue),
                  offered.contains(kind),
                  let next = puzzle(kind) else { return }
            route = next
        }
        .task(id: interfaceLocale.identifier + languageSelection) {
            generationToken = UUID()
            if generationLanguage != AppLanguage.puzzles {
                // Return to the hub; never put Spanish content under English chrome.
                // Each game persists edits under its unchanged ID on disappearance.
                route = nil
                completedResult = nil
            }
            generationLanguage = AppLanguage.puzzles
            generated = cachedGames[generationLanguage] ?? [:]
            generating.removeAll()
            await generateDailyGames()
            CloudSync.shared.sync()   // ya se sabe qué partida es la de hoy en cada juego
            #if DEBUG
            // NR_GAME=wordle opens a game directly — verification aid only.
            if let want = ProcessInfo.processInfo.environment["NR_GAME"],
               let kind = PuzzleKind(rawValue: want),
               let item = puzzle(kind) {
                route = item
            }
            if ProcessInfo.processInfo.environment["NR_GAME"] == "planes" { arcadeOpen = true; arcadeGame = .planes }
            if ProcessInfo.processInfo.environment["NR_GAME"] == "aliens" { arcadeOpen = true; arcadeGame = .aliens }
            if ProcessInfo.processInfo.environment["NR_GAME"] == "leaks" { arcadeOpen = true; arcadeGame = .leaks }
            if ProcessInfo.processInfo.environment["NR_GAME"] == "echo" { arcadeOpen = true; arcadeGame = .echo }
            // NR_SUDOKU_LEVEL=easy|medium|hard|quick (con NR_GAME=sudoku): abre uno de ese nivel en vez del diario.
            if let raw = ProcessInfo.processInfo.environment["NR_SUDOKU_LEVEL"], let level = SudokuLevel(rawValue: raw) {
                route = .s(SudokuPuzzle.make(seed: 20261206, level: level))
            }
            // NR_MURDOKU_LEVEL=easy|medium|hard (con NR_GAME=murdoku): abre un Sabueso fijo de ese nivel en vez del diario.
            if let raw = ProcessInfo.processInfo.environment["NR_MURDOKU_LEVEL"], let level = MurdokuPuzzle.Level(rawValue: raw) {
                route = .k(MurdokuPuzzle.generate(seed: 20261222, level: level))
            }
            // NR_FUEGOS=<juego>: solo los fuegos artificiales, con el color de ese juego (capturas).
            if let raw = ProcessInfo.processInfo.environment["NR_FUEGOS"], let kind = PuzzleKind(rawValue: raw) {
                try? await Task.sleep(for: .seconds(2))   // en el iPad la escena aún no está activa
                PZFireworks.launch(tint: UIColor(PZ.color(kind)))
            }
            // NR_CROSS_BIG=1 abre un crucigrama grande de 9×9 (el de los domingos), para capturas.
            if ProcessInfo.processInfo.environment["NR_CROSS_BIG"] == "1",
               let p = MiniCrosswordGenerator.generate(seed: 20261215) {
                route = .x(p)
            }
            // NR_PAYWALL=1 abre la pantalla de venta (capturas); NR_PASS=0/1 fuerza sin pagar/pagado.
            if ProcessInfo.processInfo.environment["NR_PAYWALL"] == "1" { newPuzzle(.wordle) }
            #endif
        }
        .alert(AppLanguage.text("No se pudo generar", "Could not generate puzzle"), isPresented: .constant(error != nil)) {
            Button(AppLanguage.text("Aceptar", "OK")) { error = nil }
        } message: { Text(error ?? "") }
    }

    // MARK: Header

    /// Clasificaciones de Game Center: el tiempo del diario de cada juego y el récord de cada arcade.
    private var leaderboardButton: some View {
        Button { if !GameCenter.showLeaderboards() { gameCenterOff = true } } label: {
            Image(systemName: "trophy")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(AppLanguage.text("Clasificaciones", "Leaderboards"))
        .accessibilityHint(AppLanguage.text("Las diarias cambian a medianoche, hora de Madrid (a la 1:00 en verano)", "Daily leaderboards reset at 6 p.m. Eastern (7 p.m. in summer)"))
    }

    private var generateMenu: some View {
        Menu {
            ForEach(dailies) { kind in
                if kind == .sudoku {
                    Menu(AppLanguage.text("Nuevo Sudoku", "New Sudoku"), systemImage: kind.symbol) { sudokuChoices }
                } else if kind == .murdoku {
                    Menu(AppLanguage.text("Nuevo \(kind.title)", "New \(kind.title)"), systemImage: kind.symbol) { murdokuChoices }
                } else if kind == .wordsearch {
                    Menu(AppLanguage.text("Nueva Sopa de letras", "New Word Search"), systemImage: kind.symbol) { wordSearchChoices }
                } else {
                    Button(AppLanguage.text("Nuevo \(kind.title)", "New \(kind.title)"), systemImage: kind.symbol) { newPuzzle(kind) }
                }
            }
            Divider()
            Button(AppLanguage.text("Renovar todos", "Generate all again"), systemImage: "arrow.clockwise") {
                if pass.unlocked { dailies.forEach { newPuzzle($0) } } else { newPuzzle(featured) }
            }
            #if DEBUG
            Divider()
            Section(AppLanguage.text("Pruebas", "Testing")) {
                Button(AppLanguage.text("Simular día siguiente", "Simulate next day"), systemImage: "calendar.badge.plus") {
                    shiftDebugDay(by: 1)
                }
                Button(AppLanguage.text("Simular día anterior", "Simulate previous day"), systemImage: "calendar.badge.minus") {
                    shiftDebugDay(by: -1)
                }
                if progress.debugDayOffset != 0 {
                    Button("\(AppLanguage.text("Volver a hoy", "Return to today")) (\(progress.debugDayOffset > 0 ? "+" : "")\(progress.debugDayOffset)d)",
                           systemImage: "calendar") {
                        setDebugDay(0)
                    }
                }
                Button(AppLanguage.text("Borrar progreso y reiniciar", "Clear progress and restart"), systemImage: "trash", role: .destructive) {
                    progress.resetAllProgress()
                    regenerateAllDaily()
                }
            }
            #endif
        } label: {
            Image(systemName: "plus")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(AppLanguage.text("Generar nuevos puzzles", "Generate new puzzles"))
    }

    /// Filas de juegos: una columna en iPhone, dos en iPad.
    private var hubColumns: [GridItem] {
        let column = GridItem(.flexible(), spacing: PZSpace.md)
        return hubSizeClass == .compact ? [column] : [column, column]
    }

    /// Raíz de pestaña iPhone: sin botón de salida ni topBar.
    private var isTabRoot: Bool { onExit == nil && topBar == nil }

    /// Encabezado estilo Portada; el menú de nuevos puzzles (antes en la barra) va a la derecha.
    private var tabHeader: some View {
        let streak = progress.streak
        return PortadaHeader(
            title: LocalizedStringKey(AppLanguage.text("Juegos", "Games")), userName: "",
            horizontalPadding: 0,
            detail: streak > 0 ? AppLanguage.text("Racha · \(streak) día\(streak == 1 ? "" : "s")", "Streak · \(streak) day\(streak == 1 ? "" : "s")") : nil)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 0) {
                    leaderboardButton
                    if let headerAccessory { headerAccessory }
                    generateMenu
                }
                .tint(PZColor.ink)
                .padding(.horizontal, PZSpace.xs)
                .background(PZColor.surface, in: Capsule())
                .overlay { Capsule().strokeBorder(PZColor.hairline, lineWidth: 1) }
                .padding(.top, 4)
            }
    }

    private var progressHeader: some View {
        let done = progress.doneCount
        let total = progress.todaysKinds.count
        let streak = progress.streak
        return VStack(alignment: .leading, spacing: PZSpace.md) {
            // Date and streak share the eyebrow line, so the metric below it
            // stands alone the way a masthead figure does.
            HStack(alignment: .firstTextBaseline) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)
                    .locale(AppLanguage.current.locale)))
                    .pzLabelStyle()
                Spacer(minLength: PZSpace.sm)
                if streak > 0 {
                    Text(AppLanguage.text("Racha · \(streak) día\(streak == 1 ? "" : "s")", "Streak · \(streak) day\(streak == 1 ? "" : "s")"))
                        .pzLabelStyle()
                        .accessibilityLabel(AppLanguage.text("Racha de \(streak) días", "\(streak)-day streak"))
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: PZSpace.xs + 2) {
                Text(AppLanguage.text("\(done) de \(total)", "\(done) of \(total)"))
                    .font(PZFont.display)
                    .foregroundStyle(PZColor.ink)
                Text(AppLanguage.text("completados", "completed"))
                    .font(PZFont.body)
                    .foregroundStyle(PZColor.inkSecondary)
                Spacer(minLength: 0)
            }
            // One segment per puzzle: reads as "8 puzzles" at a glance and
            // gives the header some editorial texture.
            HStack(spacing: 3) {
                ForEach(progress.todaysKinds) { kind in
                    Capsule()
                        .fill(progress.isDoneToday(kind) ? PZ.color(kind) : PZColor.hairline)
                        .frame(height: 4)
                        .animation(PZAnim.fill, value: progress.isDoneToday(kind))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AppLanguage.text("\(done) de \(total) completados hoy", "\(done) of \(total) completed today"))
        }
        .padding(.top, PZSpace.lg)
    }

    // MARK: Arcade

    /// El arcade gratis de hoy (rota cada día, el mismo para todos; regla de 2026-11-30: un arcade al día).
    private var freeArcade: PhoneArcade {
        PhoneArcade.allCases[FreeTier.freeArcadeIndex(day: PuzzleSeed.dayIndex(), count: PhoneArcade.allCases.count)]
    }
    /// Sin pagar, el gratis de hoy va primero.
    private var arcadeOrder: [PhoneArcade] {
        pass.unlocked ? PhoneArcade.allCases : [freeArcade] + PhoneArcade.allCases.filter { $0 != freeArcade }
    }
    private var arcadeLockReason: String {
        AppLanguage.text("Hoy el arcade gratis es \(freeArcade.title). Con Kuizzy completo, todos cuando quieras.",
                         "Today's free arcade is \(freeArcade.title). Kuizzy Complete unlocks them all.")
    }
    private func arcadeLocked(_ game: PhoneArcade) -> Bool { !pass.unlocked && game != freeArcade }

    private func arcadeSubtitle(_ game: PhoneArcade) -> String {
        if arcadeLocked(game) { return AppLanguage.text("Con Kuizzy completo", "With Kuizzy Complete") }
        if !pass.unlocked { return AppLanguage.text("Gratis hoy", "Free today") }
        if let kind = game.puzzleKind, let item = puzzle(kind) {
            if !progress.isDone(item.id), let note = startedNote(kind, item) { return note }
            if kind == .maze {
                return progress.best(.maze).map { AppLanguage.text("Récord: \(PuzzleTiming.clock($0))", "Best: \(PuzzleTiming.clock($0))") } ?? game.blurb
            }
        }
        let best = switch game {
        case .planes: squadronBest
        case .aliens: aliensBest
        case .leaks: leaksBest
        case .echo: echoBest
        case .arrows: ArrowsRecord.best(watch: false)
        case .maze: 0
        }
        return best > 0 ? AppLanguage.text("Récord: \(best)", "Best: \(best)") : game.blurb
    }

    /// Partida a medias de Flechazo o Laberinto.
    private func startedNote(_ kind: PuzzleKind, _ item: AnyPuzzle) -> String? {
        if kind == .arrows {
            guard let level = ArrowsSession.level(fromSaved: progress.found(item.id)) else { return nil }
            return AppLanguage.text("En curso · nivel \(level)", "In progress · level \(level)")
        }
        let spent = progress.elapsed(item.id)
        return spent > 5 ? AppLanguage.text("En curso · \(PuzzleTiming.clock(TimeInterval(spent)))", "In progress · \(PuzzleTiming.clock(TimeInterval(spent)))") : nil
    }

    /// Si dentro de la partida se pidió otra, `route` cambió con la pantalla abierta y al volver SwiftUI no lo vacía:
    /// asignar lo mismo no hacía nada y la tarjeta no abría (2026-12-26).
    private func show(_ item: AnyPuzzle) {
        guard route != nil else { route = item; return }
        route = nil
        Task { @MainActor in route = item }
    }

    private func openArcade(_ game: PhoneArcade) {
        guard !arcadeLocked(game) else {
            paywall = PaywallRequest(reason: arcadeLockReason)
            return
        }
        if let kind = game.puzzleKind {
            // Como un arcade: si la partida ya acabó, otra; si está a medias, se sigue.
            guard let item = puzzle(kind) else { return }
            if progress.isDone(item.id) { newPuzzle(kind, openWhenReady: true) } else { show(item) }
            return
        }
        arcadeGame = game
        arcadeOpen = true
    }

    private func open(_ item: AnyPuzzle, kind: PuzzleKind) {
        guard offered.contains(kind) else { return }
        // Match on the puzzle actually built for today when we have it: the
        // seed-derived id misses generators that retry with a new seed.
        let dailyID = progress.todaysPuzzleID(kind)
            ?? progress.dailyID(kind: kind, seed: PuzzleSeed.daily(kind: kind))
        guard item.id == dailyID, progress.isDoneToday(kind) else {
            show(item)
            return
        }
        let best = progress.best(kind)
        completedResult = PZResult(
            kind: kind,
            didWin: true,
            headline: AppLanguage.text("Juego de hoy completado", "Today's game completed"),
            detail: AppLanguage.text("Ya has terminado el \(kind.title) diario. Puedes jugar otro distinto.", "You have finished today's \(kind.title). You can play another puzzle."),
            metrics: best.map { [(AppLanguage.text("Récord", "Best time"), PuzzleTiming.clock($0))] } ?? [],
            shareText: AppLanguage.text("NewsRaider \(kind.title) · juego diario completado", "NewsRaider \(kind.title) · daily puzzle completed")
        )
    }

    private func rowSubtitle(_ kind: PuzzleKind, _ item: AnyPuzzle) -> String {
        if generating.contains(kind) { return AppLanguage.text("Generando…", "Generating…") }
        switch progress.state(kind) {
        case .done where kind == .fleet, .started where kind == .fleet:
            let seed = PuzzleSeed.daily(kind: kind)
            let session = FleetSession(puzzle: FleetGenerator.generate(seed: seed),
                                       saved: progress.found(progress.dailyID(kind: kind, seed: seed)))
            if session.won { return AppLanguage.text("Hecho · \(session.shots.count) disparos", "Done · \(session.shots.count) shots") }
            if session.lost { return AppLanguage.text("Hecho · se escapó la flota", "Done · the fleet got away") }
            return AppLanguage.text("En curso · ronda \(session.rounds.count + 1) de 5", "In progress · round \(session.rounds.count + 1) of 5")
        case .done:
            if let best = progress.best(kind) {
                return AppLanguage.text("Hecho · récord \(PuzzleTiming.clock(best))", "Done · best \(PuzzleTiming.clock(best))")
            }
            return AppLanguage.text("Hecho", "Done")
        case .started:
            let id = progress.dailyID(kind: kind, seed: PuzzleSeed.daily(kind: kind))
            let spent = progress.elapsed(id)
            return spent > 5 ? AppLanguage.text("En curso · \(PuzzleTiming.clock(TimeInterval(spent)))", "In progress · \(PuzzleTiming.clock(TimeInterval(spent)))") : AppLanguage.text("En curso", "In progress")
        case .fresh:
            return item.subtitle
        }
    }

    // MARK: Generation

    private func puzzle(_ kind: PuzzleKind) -> AnyPuzzle? {
        guard offered.contains(kind) else { return nil }
        guard generationLanguage == AppLanguage.puzzles else { return fallbackPuzzle(kind) }
        return generated[kind] ?? fallbackPuzzle(kind)
    }

    private func fallbackPuzzle(_ kind: PuzzleKind) -> AnyPuzzle? {
        guard AppLanguage.puzzles == .spanish else { return nil }
        switch kind {
        case .quartiles:  return fallback?.quartiles.first.map(AnyPuzzle.q)
        case .wordsearch: return fallback?.wordsearch.first.map(AnyPuzzle.w)
        case .crossword:  return fallback?.crossword.first.map(AnyPuzzle.c)
        case .maze, .wordle, .trivia, .numbers, .anygram, .hashtag, .murdle, .murdoku, .minicross, .ladder, .decoder, .arrows, .sudoku, .fleet: return nil
        }
    }

    /// `dayIndex` is only meaningful for daily puzzles; pass nil for the
    /// "generate another" path so those stay random.
    nonisolated private static func make(_ kind: PuzzleKind, seed: UInt64, dayIndex: Int? = nil, language: PuzzleLanguage,
                                         sudoku: SudokuLevel = .medium) -> AnyPuzzle? {
        guard PuzzleKind.offered(in: language).contains(kind) else { return nil }
        switch kind {
        case .quartiles:  return ProceduralPuzzleGenerator.quartiles(seed: seed).map(AnyPuzzle.q)
        case .wordsearch: return ProceduralPuzzleGenerator.wordSearch(seed: seed, size: dayIndex.map(WordSearchSize.daily) ?? .medium).map(AnyPuzzle.w)
        case .crossword:  return ProceduralPuzzleGenerator.crossword(seed: seed).map(AnyPuzzle.c)
        case .maze:       return .m(MazePuzzle.generate(seed: seed))
        case .wordle:
            if let dayIndex { return .d(WordlePuzzle.daily(dayIndex: dayIndex)) }
            return .d(WordlePuzzle.generate(seed: seed))
        case .anygram:    return AnygramPuzzle.generate(seed: seed).map(AnyPuzzle.a)
        case .fleet:      return .b(FleetGenerator.generate(seed: seed))
        case .minicross:
            if let dayIndex, let daily = MiniCrosswordGenerator.daily(dayIndex: dayIndex) { return .x(daily) }
            return MiniCrosswordGenerator.generate(seed: seed).map(AnyPuzzle.x)
        case .murdoku:    return .k(MurdokuPuzzle.generate(seed: seed, level: .daily))
        case .trivia, .numbers, .ladder, .hashtag, .murdle: return nil   // retirados: solo se conservan los case para decodificar datos antiguos
        case .decoder:    return .r(DecoderGame.make(seed: seed, spanish: language == .spanish))
        case .arrows:     return .f(ArrowsEndless.board(level: 1, seed: seed, watch: false))
        case .sudoku:
            // Diario: 9×9 con el nivel que dé la semilla. «Otro»: el nivel elegido.
            return .s(SudokuPuzzle.make(seed: seed, level: dayIndex != nil ? SudokuPuzzle.dailyLevel(seed: seed) : sudoku))
        }
    }

    /// Otro aparato ha avanzado en estos diarios.
    private func reload(_ changes: [CloudMerger.Change]) {
        for change in changes {
            let kind = change.kind
            var item = generated[kind].flatMap { $0.id == change.oldID ? $0 : nil }
            if let saved = PuzzleSnapshotStore.load(kind: kind, language: AppLanguage.puzzles, day: PuzzleSeed.dayIndex(), defaults: progress.defaults) {
                item = Self.item(saved, kind: kind)
            }
            guard let item else { continue }
            if generated[kind] == nil || generated[kind]?.id == change.oldID {   // si la tarjeta tiene ya «otro», se respeta
                generated[kind] = item
                cachedGames[AppLanguage.puzzles] = generated
            }
            if let open = route, open.id == change.oldID || open.id == item.id {
                route = item
                cloudRevision += 1
            }
        }
    }

    private static func item(_ saved: PuzzleSnapshotStore.Grid, kind: PuzzleKind) -> AnyPuzzle {
        switch saved {
        case .quartiles(let p): .q(p)
        case .wordSearch(let p): .w(p)
        case .crossword(let p): kind == .minicross ? .x(p) : .c(p)
        case .anygram(let p): .a(p)
        }
    }

    @MainActor private func generateDailyGames() async {
        let language = AppLanguage.puzzles
        let token = generationToken
        let day = PuzzleSeed.dayIndex()
        let available = PuzzleKind.offered(in: language)
        for kind in available where generated[kind] == nil {
            if let saved = PuzzleSnapshotStore.load(kind: kind, language: language, day: day,
                                                    defaults: progress.defaults) {
                // Sopa guardada con otro tamaño que el de hoy (versión anterior) y sin empezar: se cambia hoy mismo.
                if case .wordSearch(let p) = saved, p.size != WordSearchSize.daily(dayIndex: day).side, progress.state(kind) == .fresh { continue }
                let puzzle = Self.item(saved, kind: kind)
                generated[kind] = puzzle
                progress.rememberTodaysPuzzleID(puzzle.id, kind: kind)
            }
        }
        // Anygram (español) puede tardar unos segundos en generarse: si no hay uno guardado para hoy se usa el
        // incluido en la app (la primera vez, o el día en que no hubo tiempo de precalcular) y
        // no se genera nada en el arranque. El de mañana y un aleatorio se preparan en segundo plano.
        if generated[.anygram] == nil, language == .spanish, available.contains(.anygram),
           let fallbackPuzzle = AnygramDefault.puzzle,
           progress.todaysPuzzleID(.anygram) == fallbackPuzzle.id || !progress.isDone(fallbackPuzzle.id) {
            generated[.anygram] = .a(fallbackPuzzle)
            progress.rememberTodaysPuzzleID(fallbackPuzzle.id, kind: .anygram)
        }
        cachedGames[language] = generated
        AnygramPrefetch.ensureReady(language: language, defaults: progress.defaults)
        let pending = available.filter { generated[$0] == nil }
        guard !pending.isEmpty else { return }

        let today = PuzzleSeed.dayIndex()
        generating.formUnion(pending)

        // Built concurrently, not one after another. Sequentially the heavier
        // generators (crossword, anygram, minicross retry until they find a
        // valid layout) blocked everything behind them, so the last cards
        // took seconds to appear and a force-quit mid-run lost the lot.
        // Each result is published as soon as it lands, so cards fill in as
        // they are ready instead of all at the end.
        await withTaskGroup(of: (PuzzleKind, AnyPuzzle?).self) { group in
            for kind in pending {
                let seed = PuzzleSeed.daily(kind: kind)
                group.addTask(priority: .userInitiated) {
                    #if DEBUG
                    let t0 = CFAbsoluteTimeGetCurrent()
                    defer { NSLog("PZGEN %@ %d ms", kind.rawValue, Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)) }
                    #endif
                    return (kind, Self.make(kind, seed: seed, dayIndex: today, language: language))
                }
            }
            for await (kind, game) in group {
                guard !Task.isCancelled, token == generationToken,
                      language == AppLanguage.puzzles else { continue }
                if let game {
                    generated[kind] = game
                    cachedGames[language] = generated
                    remember(game)
                    // Record which concrete puzzle is today's, so completion
                    // is matched against the id that will actually be written
                    // when the player finishes — not one recomputed from the
                    // seed.
                    progress.rememberTodaysPuzzleID(game.id, kind: kind)
                    saveDailyGrid(game, kind: kind, language: language, day: today)
                }
                generating.remove(kind)
            }
        }
    }

    /// Long-press menu on a puzzle card. AppLanguage.text("Empezar de nuevo", "Start over") wipes the progress
    /// of the puzzle currently on that card without changing the puzzle
    /// itself, which is what a player wants after a wrong start; "Generar
    /// otro" replaces it with a freshly seeded one.
    @ViewBuilder private func cardMenu(_ kind: PuzzleKind, _ item: AnyPuzzle) -> some View {
        Button(AppLanguage.text("Empezar de nuevo", "Start over"), systemImage: "arrow.counterclockwise") {
            progress.reset(item.id)
            DecoderStore(defaults: progress.defaults).clear(id: item.id)
            pzHaptic()
        }
        if kind == .sudoku {
            Menu(AppLanguage.text("Generar otro", "Generate another"), systemImage: "sparkles") { sudokuChoices }
        } else if kind == .murdoku {
            Menu(AppLanguage.text("Generar otro", "Generate another"), systemImage: "sparkles") { murdokuChoices }
        } else if kind == .wordsearch {
            Menu(AppLanguage.text("Generar otra", "Generate another"), systemImage: "sparkles") { wordSearchChoices }
        } else {
            Button(AppLanguage.text("Generar otro", "Generate another"), systemImage: "sparkles") { newPuzzle(kind) }
        }
    }

    /// Fácil, Medio o Rápido (6×6): lo que se puede pedir fuera del diario.
    @ViewBuilder private var sudokuChoices: some View {
        ForEach(SudokuGame.choices, id: \.self) { level in
            Button(level == .quick ? AppLanguage.text("Rápido · 6 × 6", "Quick · 6 × 6") : level.title) {
                sudokuNext = level
                newPuzzle(.sudoku)
            }
        }
    }

    /// Sabueso fuera del diario: Fácil (sin objetos), Medio (como el diario) o Difícil.
    @ViewBuilder private var murdokuChoices: some View {
        ForEach(MurdokuPuzzle.Level.allCases, id: \.self) { level in
            Button(level.menuTitle) {
                murdokuNext = level
                newPuzzle(.murdoku)
            }
        }
    }

    /// Sopa fuera del diario: pequeña, mediana o grande.
    private var wordSearchChoices: some View {
        WordSearchSizeButtons {
            wordSearchNext = $0
            newPuzzle(.wordsearch)
        }
    }

    private func newPuzzle(_ kind: PuzzleKind, openWhenReady: Bool = false) {
        // Partidas fuera del diario: de pago (2026-11-30).
        // El arcade gratis de hoy se juega sin límite, como los demás arcades.
        guard pass.unlocked || (kind.isArcade && freeArcade.puzzleKind == kind) else {
            if kind.isArcade {
                paywall = PaywallRequest(reason: arcadeLockReason)
                return
            }
            paywall = PaywallRequest(reason: AppLanguage.text(
                kind == .wordsearch || kind == .fleet
                    ? "La \(kind.title) de hoy es gratis. Para jugar otra, y todas las que quieras, desbloquea Kuizzy completo."
                    : "El \(kind.title) de hoy es gratis. Para jugar otro, y todos los que quieras, desbloquea Kuizzy completo.",
                "Today's \(kind.title) is free. To play another, as many as you like, unlock Kuizzy Complete."))
            return
        }
        guard offered.contains(kind) else { return }
        let language = AppLanguage.puzzles
        let token = generationToken
        generating.insert(kind)
        if openWhenReady { preparingKind = kind }
        Task {
            let seed = PuzzleSeed.random()
            let recentWords: Set<String> = kind == .wordle
                ? Set(progress.recentWordleAnswers(language: language)) : Set<String>()
            let recentCrosswords = kind == .minicross ? progress.recentCrosswordWords() : []
            let defaults = progress.defaults
            let sudokuLevel = sudokuNext, murdokuLevel = murdokuNext, wordSearchSize = wordSearchNext
            let game: AnyPuzzle? = await Task.detached(priority: .userInitiated) {
                switch kind {
                case .wordle:
                    return .d(WordlePuzzle.generate(seed: seed, excluding: recentWords))
                case .anygram:
                    // Si hay uno ya preparado, instantáneo; si no, se genera (unos segundos en español).
                    if let ready = AnygramPrefetch.take(language: language, defaults: defaults) { return .a(ready) }
                    return Self.make(kind, seed: seed, language: language)
                case .minicross:
                    return MiniCrosswordGenerator.generate(seed: seed, avoiding: recentCrosswords).map(AnyPuzzle.x)
                case .murdoku:
                    return .k(MurdokuPuzzle.generate(seed: seed, level: murdokuLevel))
                case .wordsearch:
                    return ProceduralPuzzleGenerator.wordSearch(seed: seed, size: wordSearchSize).map(AnyPuzzle.w)
                default:
                    return Self.make(kind, seed: seed, language: language, sudoku: sudokuLevel)
                }
            }.value
            await MainActor.run {
                if preparingKind == kind { preparingKind = nil }
                guard token == generationToken, language == AppLanguage.puzzles else { return }
                if let game {
                    generated[kind] = game
                    cachedGames[language] = generated
                    remember(game)
                    if openWhenReady { route = game }
                } else { error = AppLanguage.text("Prueba de nuevo: esta semilla no produjo una rejilla válida.", "Try again: this seed did not produce a valid grid.") }
                generating.remove(kind)
                if kind == .anygram { AnygramPrefetch.ensureReady(language: language, defaults: progress.defaults) }
            }
        }
    }

    private func saveDailyGrid(_ game: AnyPuzzle, kind: PuzzleKind, language: PuzzleLanguage, day: Int) {
        let grid: PuzzleSnapshotStore.Grid
        switch game {
        case .q(let p): grid = .quartiles(p)
        case .w(let p): grid = .wordSearch(p)
        case .c(let p), .x(let p): grid = .crossword(p)
        case .a(let p): grid = .anygram(p)
        default: return
        }
        PuzzleSnapshotStore.save(grid, kind: kind, language: language, day: day, defaults: progress.defaults)
    }

    /// Records what a freshly built puzzle used, so later rounds can avoid it.
    @MainActor private func remember(_ game: AnyPuzzle) {
        switch game {
        case .d(let wordle):
            progress.rememberWordleAnswer(wordle.answer, language: PuzzleLanguage.from(puzzleID: wordle.id))
        case .x(let crossword):
            progress.rememberCrosswordWords(crossword.entries.map(\.word))
        default:
            break
        }
    }

    // MARK: Testing helpers

    #if DEBUG
    private func shiftDebugDay(by delta: Int) {
        setDebugDay(progress.debugDayOffset + delta)
    }

    private func setDebugDay(_ value: Int) {
        progress.debugDayOffset = value
        regenerateAllDaily()
    }

    /// Drops the cached puzzles so the daily set is rebuilt for the new date.
    private func regenerateAllDaily() {
        generationToken = UUID()
        cachedGames.removeAll()
        generated.removeAll()
        generating.removeAll()
        Task { await generateDailyGames() }
    }
    #endif

    @ViewBuilder private func destination(_ item: AnyPuzzle) -> some View {
        Group {
            switch item {
            case .q(let p):
                if offered.contains(.quartiles) { QuartilesGame(puzzle: p) }
            case .w(let p): WordSearchGame(puzzle: p)
            case .c(let p): CrosswordGame(puzzle: p)
            case .m(let p): MazeGame(puzzle: p)
            case .d(let p): WordleGame(puzzle: p)
            case .a(let p): AnygramGame(puzzle: p)
            case .b(let p): FleetGame(puzzle: p)
            case .k(let p): MurdokuGame(puzzle: p)
            case .x(let p): CrosswordGame(puzzle: p)
            case .r(let g): DecoderGameView(game: g)
            case .f(let p): ArrowsGame(puzzle: p)
            case .s(let p): SudokuGame(puzzle: p)
            }
        }
        .id("\(item.id)#\(cloudRevision)") // cada partida es una vista nueva: no hereda el estado de la anterior del mismo juego
        .overlay {
            if let kind = preparingKind {
                ZStack {
                    Rectangle().fill(.black.opacity(0.35)).ignoresSafeArea()
                    VStack(spacing: PZSpace.sm) {
                        ProgressView().controlSize(.large)
                        Text(AppLanguage.text("Preparando otro \(kind.title)…", "Preparing another \(kind.title)…"))
                            .font(PZFont.section)
                            .foregroundStyle(PZColor.ink)
                    }
                    .padding(PZSpace.lg)
                    .background(PZColor.surface, in: PZRadius.rect(PZRadius.tile))
                    .accessibilityElement(children: .combine)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: preparingKind)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}

enum AnyPuzzle: Identifiable, Sendable, Hashable {
    case q(QuartilePuzzle), w(WordSearchPuzzle), c(CrosswordPuzzle), m(MazePuzzle), d(WordlePuzzle)
    case a(AnygramPuzzle), b(FleetPuzzle)
    case k(MurdokuPuzzle)
    case x(CrosswordPuzzle)
    case r(DecoderGame)
    case f(ArrowPuzzle)
    case s(SudokuPuzzle)
    var id: String {
        switch self {
        case .q(let p): return p.id
        case .w(let p): return p.id
        case .c(let p): return p.id
        case .m(let p): return p.id
        case .d(let p): return p.id
        case .a(let p): return p.id
        case .b(let p): return p.id
        case .k(let p): return p.id
        case .x(let p): return p.id
        case .r(let g): return g.id
        case .f(let p): return p.id
        case .s(let p): return p.id
        }
    }
    var subtitle: String {
        switch self {
        case .q(let p): return AppLanguage.text("\(p.tiles.count) fichas", "\(p.tiles.count) tiles")
        case .w(let p): return AppLanguage.text("\(p.words.count) palabras", "\(p.words.count) words")
        case .c(let p): return AppLanguage.text("\(p.entries.count) definiciones", "\(p.entries.count) clues")
        case .m(let p): return "\(p.cols) × \(p.rows)"
        case .d:        return AppLanguage.text("6 intentos", "6 attempts")
        case .a(let p): return AppLanguage.text("\(p.answers.count) palabras cruzadas", "\(p.answers.count) crossing words")
        case .b:        return AppLanguage.text("7 × 7 · 5 rondas de 3 disparos", "7 × 7 · 5 rounds of 3 shots")
        case .k(let p): return AppLanguage.text("\(p.size) × \(p.size) · \(p.suspects.count) sospechosos", "\(p.size) × \(p.size) · \(p.suspects.count) suspects") + " · \(p.level.title)"
        case .x(let p): return AppLanguage.text("\(p.entries.count) palabras cruzadas", "\(p.entries.count) crossing words")
        case .r:        return AppLanguage.text("4 casillas · 6 colores · 7 intentos", "4 slots · 6 colours · 7 attempts")
        case .f:        return AppLanguage.text("Sin fin · 3 vidas", "Endless · 3 lives")
        case .s(let p): return "\(p.size) × \(p.size) · \(p.level.title)"
        }
    }
    static func == (a: AnyPuzzle, b: AnyPuzzle) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - Featured card

/// Tarjeta destacada de la portada (docs/DISENO.md): icono del juego en un
/// azulejo con su tinta, insignia de estado, título y la única acción
/// principal de la pantalla. Sin alto fijo: crece con Dynamic Type.
struct PZFeaturedCard: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @AppStorage(PZCardStyle.candyKey) private var candy = false
    let kind: PuzzleKind
    let subtitle: String
    let state: PuzzleState
    let generating: Bool

    private var ink: Color { PZ.color(kind) }

    var body: some View {
        let _ = languageSelection
        VStack(alignment: .leading, spacing: PZSpace.lg) {
            HStack(alignment: .top, spacing: PZSpace.md) {
                PZCandyTile(symbol: kind.symbol, color: ink, side: 56, symbolSize: 26, frosted: candy, art: PZCardStyle.art(kind.rawValue))
                    .accessibilityHidden(true)
                Spacer(minLength: PZSpace.sm)
                PZCapsuleBadge(text: heroEyebrow, color: candy ? .white : badgeColor)
            }
            VStack(alignment: .leading, spacing: PZSpace.xs + 2) {
                Text(kind.title)
                    .font(PZFont.hero)
                    .foregroundStyle(PZCardStyle.ink(candy))
                    .fixedSize(horizontal: false, vertical: true)
                Text(kind.blurb)
                    .font(PZFont.lede)
                    .foregroundStyle(PZCardStyle.secondary(candy))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: PZSpace.sm) {
                Text(generating ? AppLanguage.text("Generando…", "Generating…") : subtitle)
                    .font(PZFont.caption)
                    .foregroundStyle(PZCardStyle.secondary(candy))
                Spacer(minLength: 0)
                if generating { ProgressView().tint(candy ? .white : ink) }
            }
            if candy {
                Text(heroAction)
                    .font(PZFont.action)
                    .foregroundStyle(ink.mix(with: .black, by: 0.45))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(.white, in: Capsule())
            } else {
                Text(heroAction)
                    .pzPrimaryPill()
            }
        }
        .padding(PZSpace.xl)
        .pzGlassCard(ink, radius: PZRadius.hero, candy: candy, art: PZCardStyle.cardArt(kind.rawValue, hero: true))
        .accessibilityElement(children: .combine)
        .accessibilityHint(state.hint)
    }

    private var badgeColor: Color {
        switch state {
        case .fresh:   return PZColor.success
        case .started: return PZColor.accent
        case .done:    return PZColor.danger
        }
    }

    private var heroEyebrow: String {
        switch state {
        case .fresh:   return AppLanguage.text("Empieza por aquí", "Start here")
        case .started: return AppLanguage.text("En curso", "In progress")
        case .done:    return AppLanguage.text("Hecho", "Done")
        }
    }

    private var heroAction: String {
        switch state {
        case .fresh:   return AppLanguage.text("Jugar", "Play")
        case .started: return AppLanguage.text("Continuar", "Continue")
        case .done:    return AppLanguage.text("Repetir", "Play again")
        }
    }

}

/// Estado de un juego en su fila: nada si no se ha tocado, «En curso» en
/// azul claro, «Hecho» en coral. Siempre con texto.
struct PZStateBadge: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let kind: PuzzleKind
    let state: PuzzleState
    /// Sobre tarjeta de color (`PZCardStyle`): insignia en blanco.
    var onColor = false

    var body: some View {
        let _ = languageSelection
        Group {
            switch state {
            case .fresh:
                EmptyView()
            case .started:
                PZCapsuleBadge(text: AppLanguage.text("En curso", "In progress"), color: onColor ? .white : PZColor.accent)
            case .done:
                PZCapsuleBadge(text: AppLanguage.text("Hecho", "Done"), color: onColor ? .white : PZColor.danger)
            }
        }
        .accessibilityHidden(true)
    }
}

extension PuzzleState {
    var label: String {
        switch self {
        case .fresh:   return AppLanguage.text("Sin empezar", "Not started")
        case .started: return AppLanguage.text("Empezado", "Started")
        case .done:    return AppLanguage.text("Completado", "Completed")
        }
    }
    var hint: String {
        switch self {
        case .fresh:   return AppLanguage.text("Abrir juego", "Open game")
        case .started: return AppLanguage.text("Continuar partida", "Continue game")
        case .done:    return AppLanguage.text("Repetir partida", "Play again")
        }
    }
}

// MARK: - Game card

/// Fila de juego en tarjeta: icono redondo con la tinta del juego, título,
/// detalle, insignia de estado y flecha.
/// Tarjeta de un juego de acción (sin estado diario): mismo aspecto que `PZGameCard`.
struct PZArcadeCard: View {
    let title: String
    let symbol: String
    let color: Color
    var art: String? = nil
    let subtitle: String
    var locked = false
    @AppStorage(PZCardStyle.candyKey) private var candy = false

    var body: some View {
        HStack(spacing: PZSpace.md) {
            PZCandyTile(symbol: symbol, color: color, frosted: candy, art: art)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PZSpace.xxs) {
                Text(title).font(PZFont.title).foregroundStyle(PZCardStyle.ink(candy))
                Text(subtitle).font(PZFont.caption).foregroundStyle(PZCardStyle.secondary(candy)).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: PZSpace.sm)
            if locked {
                Image(systemName: "lock.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PZCardStyle.secondary(candy))
                    .accessibilityHidden(true)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PZCardStyle.tertiary(candy))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, PZSpace.lg)
        .padding(.vertical, PZSpace.md)
        .frame(minHeight: 72)
        .pzGlassCard(color, candy: candy, art: art.map { $0 + "-row" })
        .accessibilityElement(children: .combine)
        .accessibilityValue(locked ? AppLanguage.text("Bloqueado hoy", "Locked today") : "")
        .opacity(locked ? 0.72 : 1)
    }
}

/// Arcades del iPhone. El orden fija cuál es el gratis cada día. Flechazo y Laberinto (2026-12-22) son además `PuzzleKind`.
enum PhoneArcade: String, CaseIterable, Hashable {
    case planes, aliens, leaks, echo, arrows, maze
    var puzzleKind: PuzzleKind? {
        switch self { case .arrows: .arrows; case .maze: .maze; default: nil }
    }
    var title: String {
        switch self { case .planes: Squadron.title; case .aliens: PhoneAliens.title; case .leaks: PhoneLeaks.title; case .echo: PhoneEcho.title; case .arrows: PuzzleKind.arrows.title; case .maze: PuzzleKind.maze.title }
    }
    var color: Color {
        switch self { case .planes: Squadron.color; case .aliens: PhoneAliens.color; case .leaks: PhoneLeaks.color; case .echo: PhoneEcho.color; case .arrows: PZ.arrows; case .maze: PZ.maze }
    }
    var symbol: String {
        switch self { case .planes: "airplane"; case .aliens: PZPixelAlien.symbol; case .leaks: "drop.fill"; case .echo: "circle.grid.2x2.fill"; case .arrows: PuzzleKind.arrows.symbol; case .maze: PuzzleKind.maze.symbol }
    }
    var blurb: String {
        switch self { case .planes: Squadron.blurb; case .aliens: PhoneAliens.blurb; case .leaks: PhoneLeaks.blurb; case .echo: PhoneEcho.blurb; case .arrows: PuzzleKind.arrows.blurb; case .maze: PuzzleKind.maze.blurb }
    }
}

struct PZGameCard: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let kind: PuzzleKind
    let subtitle: String
    let state: PuzzleState
    let generating: Bool
    @AppStorage(PZCardStyle.candyKey) private var candy = false

    var body: some View {
        let _ = languageSelection
        HStack(spacing: PZSpace.md) {
            PZCandyTile(symbol: kind.symbol, color: PZ.color(kind), frosted: candy, art: PZCardStyle.art(kind.rawValue))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PZSpace.xxs) {
                Text(kind.title)
                    .font(PZFont.title)
                    .foregroundStyle(PZCardStyle.ink(candy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                Text(generating ? AppLanguage.text("Generando…", "Generating…") : subtitle)
                    .font(PZFont.caption)
                    .foregroundStyle(PZCardStyle.secondary(candy))
                    .lineLimit(1)
            }
            Spacer(minLength: PZSpace.sm)
            if generating {
                ProgressView().controlSize(.small).tint(candy ? .white : nil)
            } else {
                PZStateBadge(kind: kind, state: state, onColor: candy)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PZCardStyle.tertiary(candy))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, PZSpace.lg)
        .padding(.vertical, PZSpace.md)
        .frame(minHeight: 72)
        .pzGlassCard(PZ.color(kind), candy: candy, art: PZCardStyle.cardArt(kind.rawValue, hero: false))
        .accessibilityElement(children: .combine)
        .accessibilityValue(state.label)
        .accessibilityHint(state.hint)
    }
}
#endif
