//
//  WatchArrowsView.swift — Quizzy Watch
//  Flechazo en el reloj: tablero a toda la pantalla; se toca la flecha. Mismas reglas y dibujo que el iPhone
//  (`ArrowsModel.swift`, `ArrowsBoard.swift`). Desde 2026-12-01, partida sin fin: niveles de 4×4 a 6×6 cada
//  vez más enrevesados, 3 vidas en total (cada choque quita una). Puntuación = niveles superados.
//

import SwiftUI

struct WatchArrowsView: View {
    /// Nivel 1 de la partida (su id guarda el progreso; su semilla da los niveles).
    let puzzle: ArrowPuzzle
    let onAnother: () -> Void

    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var session: ArrowsSession
    @State private var flights: [ArrowFlight] = []
    @State private var finished = false
    @State private var changingLevel = false
    @State private var showResult = false
    @State private var loaded = false

    init(puzzle: ArrowPuzzle, onAnother: @escaping () -> Void) {
        self.puzzle = puzzle
        self.onAnother = onAnother
        _session = State(initialValue: ArrowsSession(seed: puzzle.seed, watch: true))
    }

    private var hearts: String {
        String(repeating: "♥", count: session.lives) + String(repeating: "♡", count: ArrowsEndless.lives - session.lives)
    }

    var body: some View {
        Group {
            if showResult {
                ScrollView {
                    let best = ArrowsRecord.best(watch: true)
                    WResultPanel(kind: .arrows, won: session.cleared > 0,
                                 headline: AppLanguage.text("\(session.cleared) niveles", "\(session.cleared) levels"),
                                 detail: AppLanguage.text("Sin vidas en el nivel \(session.level) · récord \(best)",
                                                          "Out of lives on level \(session.level) · best \(best)"),
                                 onAnother: onAnother)
                }
            } else {
                ArrowsBoard(run: session.run, flights: flights, compact: true) { tap($0) }
                    .id(session.level)
                    .transition(.opacity)
                    .padding(.horizontal, 2)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(AppLanguage.text("\(PuzzleKind.arrows.title), nivel \(session.level)", "\(PuzzleKind.arrows.title), level \(session.level)"))
                    .accessibilityValue(AppLanguage.text("Quedan \(session.run.left) flechas y \(session.lives) vidas", "\(session.run.left) arrows and \(session.lives) lives left"))
                    .accessibilityActions {
                        ForEach(session.puzzle.arrows.indices.filter { !session.run.removed.contains($0) }, id: \.self) { i in
                            Button(ArrowsBoard.describe(session.puzzle, i)) { tap(i) }
                        }
                    }
            }
        }
        .navigationTitle(showResult ? "" : AppLanguage.text("N\(session.level) \(hearts)", "L\(session.level) \(hearts)"))
        .onAppear {
            guard !loaded else { return }
            loaded = true
            session = ArrowsSession(seed: puzzle.seed, watch: true, saved: progress.found(puzzle.id))
            finished = progress.isDone(puzzle.id) || session.over
            showResult = finished
        }
    }

    private func tap(_ i: Int) {
        guard !finished, !changingLevel else { return }
        switch session.tap(i) {
        case .freed:
            launch(ArrowFlight(arrow: i, kind: .out, start: Date()))
            WHaptics.tick()
        case .blocked(let by, let free):
            launch(ArrowFlight(arrow: i, kind: .bump(free: free, blocker: by), start: Date()))
            WHaptics.error()
        case .none:
            return
        }
        progress.setFound(puzzle.id, session.saved)
        if session.over { finish() }
        else if session.run.solved { nextLevel() }
    }

    private func launch(_ f: ArrowFlight) {
        flights.append(f)
        let id = f.id, wait = f.duration(session.puzzle)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            flights.removeAll { $0.id == id }
        }
    }

    private func nextLevel() {
        changingLevel = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.6))
            WHaptics.success()
            withAnimation {
                session.advance()
                flights = []
            }
            progress.setFound(puzzle.id, session.saved)
            changingLevel = false
        }
    }

    private func finish() {
        finished = true
        ArrowsRecord.note(session.cleared, watch: true)
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation { showResult = true }
        }
    }
}
