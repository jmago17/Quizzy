//
//  WatchArrowsView.swift — Quizzy Watch
//  Flechazo en el reloj (2026-11-30): tablero 6×6 a toda la pantalla; se toca la flecha. Mismas
//  reglas y dibujo que el iPhone (`ArrowsModel.swift`, `ArrowsBoard.swift`). Choque = +5 s.
//

import SwiftUI

struct WatchArrowsView: View {
    let puzzle: ArrowPuzzle
    let onAnother: () -> Void

    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var run: ArrowsRun
    @State private var flights: [ArrowFlight] = []
    @State private var elapsed = 0
    @State private var finished = false
    @State private var showResult = false
    @State private var loaded = false

    init(puzzle: ArrowPuzzle, onAnother: @escaping () -> Void) {
        self.puzzle = puzzle
        self.onAnother = onAnother
        _run = State(initialValue: ArrowsRun(puzzle: puzzle))
    }

    var body: some View {
        Group {
            if showResult {
                ScrollView {
                    WResultPanel(kind: .arrows, won: true,
                                 headline: run.mistakes == 0 ? AppLanguage.text("¡Limpio!", "Clean!") : AppLanguage.text("¡Fuera todas!", "All out!"),
                                 detail: AppLanguage.text("\(wTime(elapsed)) · \(run.mistakes) choques", "\(wTime(elapsed)) · \(run.mistakes) crashes"),
                                 onAnother: onAnother)
                }
            } else {
                ArrowsBoard(run: run, flights: flights, compact: true) { tap($0) }
                    .padding(.horizontal, 2)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PuzzleKind.arrows.title)
                    .accessibilityValue(AppLanguage.text("Quedan \(run.left) flechas", "\(run.left) arrows left"))
                    .accessibilityActions {
                        ForEach(puzzle.arrows.indices.filter { !run.removed.contains($0) }, id: \.self) { i in
                            Button(ArrowsBoard.describe(puzzle, i)) { tap(i) }
                        }
                    }
            }
        }
        .navigationTitle(showResult ? "" : "\(run.left) · \(wTime(elapsed))")
        .wClock(puzzle.id, running: !finished, elapsed: $elapsed)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            run = ArrowsRun(puzzle: puzzle, saved: progress.found(puzzle.id))
            elapsed = progress.elapsed(puzzle.id)
            finished = progress.isDone(puzzle.id)
            showResult = finished
        }
    }

    private func tap(_ i: Int) {
        guard !finished else { return }
        switch run.tap(i) {
        case .freed:
            launch(ArrowFlight(arrow: i, kind: .out, start: Date()))
            WHaptics.tick()
        case .blocked(let by, let free):
            launch(ArrowFlight(arrow: i, kind: .bump(free: free, blocker: by), start: Date()))
            elapsed += 5
            WHaptics.error()
        case .none:
            return
        }
        progress.setFound(puzzle.id, run.saved)
        progress.setElapsed(puzzle.id, elapsed)
        if run.solved { complete() }
    }

    private func launch(_ f: ArrowFlight) {
        flights.append(f)
        let id = f.id, wait = f.duration(puzzle)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            flights.removeAll { $0.id == id }
        }
    }

    private func complete() {
        finished = true
        progress.markDone(puzzle.id)
        progress.setElapsed(puzzle.id, elapsed)
        progress.recordTime(TimeInterval(max(5, elapsed)), kind: .arrows, puzzleID: puzzle.id)
        progress.noteDayIfComplete()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            WHaptics.success()
            withAnimation { showResult = true }
        }
    }
}
