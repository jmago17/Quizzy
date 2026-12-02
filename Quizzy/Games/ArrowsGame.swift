#if os(iOS)
//
//  ArrowsGame.swift — Flechazo en el iPhone. Reglas: `ArrowsModel.swift`; tablero: `ArrowsBoard.swift`.
//  Desde 2026-12-01 es una partida sin fin: niveles cada vez más grandes y enrevesados (de 5×6 a 10×13) y
//  3 vidas en total; cada choque quita una. Puntuación = niveles superados. Pista: una por nivel, gratis.
//

import SwiftUI

struct ArrowsGame: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    /// Nivel 1 de la partida: su id es el que guarda el progreso y su semilla da los niveles siguientes.
    let puzzle: ArrowPuzzle
    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var session: ArrowsSession
    @State private var flights: [ArrowFlight] = []
    @State private var hint: Int?
    @State private var hintUsedLevel = 0
    @State private var finished = false
    @State private var changingLevel = false
    @State private var result: PZResult?
    @State private var toast: PZToast?

    init(puzzle: ArrowPuzzle) {
        self.puzzle = puzzle
        _session = State(initialValue: ArrowsSession(seed: puzzle.seed, watch: false))
    }

    private var run: ArrowsRun { session.run }
    private var board: ArrowPuzzle { session.puzzle }

    var body: some View {
        let _ = languageSelection
        VStack(spacing: PZSpace.md) {
            HStack(alignment: .bottom) {
                PZStat(label: AppLanguage.text("Nivel", "Level"), value: "\(session.level)")
                Spacer()
                PZStat(label: AppLanguage.text("Flechas", "Arrows"), value: "\(run.left)")
                Spacer()
                VStack(alignment: .trailing, spacing: PZSpace.xxs) {
                    Text(AppLanguage.text("Vidas", "Lives")).pzLabelStyle()
                    ArrowsLives(lives: session.lives, size: 17).frame(height: 28)
                }
            }
            .padding(.horizontal, PZSpace.xl)

            ArrowsBoard(run: run, flights: flights, hint: hint) { tap($0) }
                .id(session.level)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
                .padding(PZSpace.md)
                .background {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(LinearGradient(colors: [PZColor.surface.mix(with: .white, by: 0.06), PZColor.surface.mix(with: .black, by: 0.10)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay { RoundedRectangle(cornerRadius: 18).stroke(LinearGradient(colors: [.white.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
                        .shadow(color: .black.opacity(0.4), radius: 10, y: 5)
                }
                .padding(.horizontal, PZSpace.lg)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(AppLanguage.text("\(PuzzleKind.arrows.title), nivel \(session.level)", "\(PuzzleKind.arrows.title), level \(session.level)"))
                .accessibilityValue(AppLanguage.text("Quedan \(run.left) flechas y \(session.lives) vidas", "\(run.left) arrows and \(session.lives) lives left"))
                .accessibilityActions {
                    // VoiceOver: una acción por flecha que queda (el dibujo no se puede recorrer casilla a casilla).
                    ForEach(board.arrows.indices.filter { !run.removed.contains($0) }, id: \.self) { i in
                        Button(ArrowsBoard.describe(board, i)) { tap(i) }
                    }
                }

            Text(AppLanguage.text("Toca una flecha: sale si su camino está libre. Cada choque, una vida.",
                                  "Tap an arrow: it leaves if its path is clear. Each crash costs a life."))
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, PZSpace.xl)
            Spacer(minLength: 0)
        }
        .padding(.top, PZSpace.md)
        .background(PZGameBackdrop(color: PZ.arrows))
        .navigationTitle(PuzzleKind.arrows.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(AppLanguage.text("Empezar de nuevo", "Start over"), systemImage: "arrow.clockwise") {
                    progress.reset(puzzle.id)
                    session = ArrowsSession(seed: puzzle.seed, watch: false)
                    flights = []; hint = nil; hintUsedLevel = 0; finished = false; changingLevel = false; result = nil
                    pzHaptic()
                }
                .accessibilityHint(AppLanguage.text("Vuelve al nivel 1 con las 3 vidas", "Back to level 1 with 3 lives"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                let available = !finished && !changingLevel && hintUsedLevel != session.level
                Button { showHint() } label: {
                    Image(systemName: available ? "lightbulb.fill" : "lightbulb")
                        .foregroundStyle(available ? PZ.arrows : PZColor.inkTertiary)
                }
                .disabled(!available)
                .accessibilityLabel(AppLanguage.text("Pista", "Hint"))
                .accessibilityHint(AppLanguage.text("Señala una flecha que puede salir. Una por nivel.", "Points out an arrow that can leave. One per level."))
            }
        }
        .pzRules(.arrows)
        .pzToast($toast)
        .onAppear {
            finished = progress.isDone(puzzle.id)
            session = ArrowsSession(seed: puzzle.seed, watch: false, saved: progress.found(puzzle.id))
            #if DEBUG
            // NR_ARROWS_LEVEL=n: salta al nivel n; NR_ARROWS_LEFT=n: deja n flechas. Para capturas.
            if let n = Int(ProcessInfo.processInfo.environment["NR_ARROWS_LEVEL"] ?? ""), session.level == 1 { session.debugJump(to: n) }
            if let n = Int(ProcessInfo.processInfo.environment["NR_ARROWS_LEFT"] ?? ""), run.order.isEmpty {
                for i in board.solution.dropLast(n) { session.debugFree(i) }
            }
            #endif
            if session.over, !finished { finish() }
        }
        .sheet(item: $result) { PZResultSheet(result: $0) }
    }

    private func tap(_ i: Int) {
        guard !finished, !changingLevel else { return }
        let outcome = session.tap(i)
        let now = Date()
        switch outcome {
        case .freed:
            if hint == i { hint = nil }
            launch(ArrowFlight(arrow: i, kind: .out, start: now))
            PZHaptics.tick()
        case .blocked(let by, let free):
            launch(ArrowFlight(arrow: i, kind: .bump(free: free, blocker: by), start: now))
            toast = PZToast(text: session.over
                            ? AppLanguage.text("¡Choque! Sin vidas", "Crash! No lives left")
                            : AppLanguage.text("¡Choque! Quedan \(session.lives)", "Crash! \(session.lives) left"),
                            kind: .error)
            PZHaptics.error()
        case .none:
            return
        }
        progress.setFound(puzzle.id, session.saved)
        if session.over { finish() }
        else if run.solved { nextLevel() }
    }

    private func launch(_ f: ArrowFlight) {
        flights.append(f)
        let id = f.id, wait = f.duration(board)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            flights.removeAll { $0.id == id }
        }
    }

    private func showHint() {
        guard let i = run.freeArrow() else { return }
        progress.addHint(puzzle.id)
        hintUsedLevel = session.level
        hint = i
    }

    /// Nivel vacío: se ve salir la última flecha, aviso, y el siguiente tablero (más grande).
    private func nextLevel() {
        changingLevel = true
        let done = session.level
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.6))
            PZHaptics.success()
            toast = PZToast(text: AppLanguage.text("Nivel \(done) superado", "Level \(done) cleared"), kind: .success)
            try? await Task.sleep(for: .seconds(0.5))
            withAnimation(.spring(duration: 0.4)) {
                session.advance()
                flights = []
                hint = nil
            }
            progress.setFound(puzzle.id, session.saved)
            changingLevel = false
        }
    }

    private func finish() {
        finished = true
        let cleared = session.cleared, reached = session.level
        let record = ArrowsRecord.note(cleared, watch: false)
        let best = ArrowsRecord.best(watch: false)
        if progress.todaysPuzzleID(.arrows, language: .spanish) == puzzle.id {
            GameCenter.submit(cleared, board: GameCenterBoards.daily(.arrows, language: .spanish))
        }
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        Task { @MainActor in
            // Que se vea el choque antes de la hoja de resultado.
            try? await Task.sleep(for: .seconds(0.8))
            result = PZResult(
                kind: .arrows,
                didWin: cleared > 0,
                headline: record && cleared > 0 ? AppLanguage.text("¡Récord! \(cleared) niveles", "New best! \(cleared) levels")
                                                : AppLanguage.text("Sin vidas en el nivel \(reached)", "Out of lives on level \(reached)"),
                detail: AppLanguage.text("Cada nivel es más grande y enrevesado que el anterior.", "Each level is bigger and trickier than the last."),
                metrics: [
                    (AppLanguage.text("Superados", "Cleared"), "\(cleared)"),
                    (AppLanguage.text("Récord", "Best"), "\(best)")
                ],
                shareText: AppLanguage.text("Flechazo · \(cleared) niveles superados", "Fly Out · \(cleared) levels cleared"))
        }
    }
}
#endif
