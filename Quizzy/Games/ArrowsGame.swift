#if os(iOS)
//
//  ArrowsGame.swift — Flechazo en el iPhone (2026-11-30). Reglas: `ArrowsModel.swift`; tablero: `ArrowsBoard.swift`.
//  Tablero 9×12. Cada choque suma 5 s; la pista (bombilla) señala una flecha libre y suma lo de siempre.
//

import SwiftUI
import Combine

struct ArrowsGame: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let puzzle: ArrowPuzzle
    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var run: ArrowsRun
    @State private var flights: [ArrowFlight] = []
    @State private var hint: Int?
    @State private var elapsed = 0
    @State private var finished = false
    @State private var result: PZResult?
    @State private var toast: PZToast?

    static let crashPenalty = 5
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(puzzle: ArrowPuzzle) {
        self.puzzle = puzzle
        _run = State(initialValue: ArrowsRun(puzzle: puzzle))
    }

    var body: some View {
        let _ = languageSelection
        VStack(spacing: PZSpace.md) {
            HStack {
                PZStat(label: AppLanguage.text("Flechas", "Arrows"), value: "\(run.left)")
                Spacer()
                PZStat(label: AppLanguage.text("Choques", "Crashes"), value: "\(run.mistakes)")
                Spacer()
                PZStat(label: AppLanguage.text("Tiempo", "Time"), value: PuzzleTiming.clock(TimeInterval(elapsed)), alignment: .trailing)
            }
            .padding(.horizontal, PZSpace.xl)

            ArrowsBoard(run: run, flights: flights, hint: hint) { tap($0) }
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
                .accessibilityLabel(PuzzleKind.arrows.title)
                .accessibilityValue(AppLanguage.text("Quedan \(run.left) flechas", "\(run.left) arrows left"))
                .accessibilityActions {
                    // VoiceOver: una acción por flecha que queda (el dibujo no se puede recorrer casilla a casilla).
                    ForEach(puzzle.arrows.indices.filter { !run.removed.contains($0) }, id: \.self) { i in
                        Button(ArrowsBoard.describe(puzzle, i)) { tap(i) }
                    }
                }

            Text(AppLanguage.text("Toca una flecha: sale si su camino está libre", "Tap an arrow: it leaves if its path is clear"))
                .font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.top, PZSpace.md)
        .background(PZGameBackdrop(color: PZ.arrows))
        .navigationTitle(PuzzleKind.arrows.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(AppLanguage.text("Reiniciar", "Restart"), systemImage: "arrow.clockwise") {
                    progress.reset(puzzle.id)
                    run = ArrowsRun(puzzle: puzzle)
                    flights = []; hint = nil; elapsed = 0; finished = false; result = nil
                    pzHaptic()
                }
                .accessibilityHint(AppLanguage.text("Vuelve a poner todas las flechas y el tiempo a cero", "Put every arrow back and reset the time"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                PZHintButton(kind: .arrows, isAvailable: !finished, used: progress.hintsUsed(puzzle.id)) { showHint() }
            }
        }
        .pzRules(.arrows)
        .pzToast($toast)
        .onAppear {
            elapsed = progress.elapsed(puzzle.id)
            finished = progress.isDone(puzzle.id)
            run = ArrowsRun(puzzle: puzzle, saved: progress.found(puzzle.id))
            #if DEBUG
            // NR_ARROWS_LEFT=n: deja n flechas (las últimas de la solución), para capturas.
            if let n = Int(ProcessInfo.processInfo.environment["NR_ARROWS_LEFT"] ?? ""), run.order.isEmpty {
                for i in puzzle.solution.dropLast(n) { _ = run.tap(i) }
            }
            #endif
        }
        .onReceive(tick) { _ in
            guard !finished else { return }
            elapsed += 1
            if elapsed % 5 == 0 { progress.setElapsed(puzzle.id, elapsed) }
        }
        .sheet(item: $result) { PZResultSheet(result: $0) }
    }

    private func tap(_ i: Int) {
        guard !finished else { return }
        let outcome = run.tap(i)
        let now = Date()
        switch outcome {
        case .freed:
            if hint == i { hint = nil }
            launch(ArrowFlight(arrow: i, kind: .out, start: now))
            PZHaptics.tick()
        case .blocked(let by, let free):
            launch(ArrowFlight(arrow: i, kind: .bump(free: free, blocker: by), start: now))
            elapsed += Self.crashPenalty
            toast = PZToast(text: AppLanguage.text("¡Choque! +\(Self.crashPenalty) s", "Crash! +\(Self.crashPenalty) s"), kind: .error)
            PZHaptics.error()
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

    private func showHint() {
        guard let i = run.freeArrow() else { return }
        progress.addHint(puzzle.id)
        elapsed += PZHintButton.penalty
        progress.setElapsed(puzzle.id, elapsed)
        hint = i
    }

    private func complete() {
        finished = true
        let avg = PuzzleTiming.average(kind: .arrows, itemCount: puzzle.arrows.count)
        progress.setElapsed(puzzle.id, elapsed)
        progress.recordTime(TimeInterval(elapsed), kind: .arrows, puzzleID: puzzle.id)
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        let mistakes = run.mistakes
        Task { @MainActor in
            // Que se vea salir la última flecha antes de la hoja de resultado.
            try? await Task.sleep(for: .seconds(0.7))
            PZHaptics.success()
            result = PZResult(
                kind: .arrows,
                didWin: true,
                headline: mistakes == 0 ? AppLanguage.text("¡Sin un choque!", "Not a single crash!") : AppLanguage.text("¡Tablero limpio!", "Board cleared!"),
                detail: PuzzleTiming.comparison(elapsed: TimeInterval(elapsed), average: avg.seconds, personal: avg.personal, kind: .arrows),
                metrics: [
                    (AppLanguage.text("Flechas", "Arrows"), "\(puzzle.arrows.count)"),
                    (AppLanguage.text("Choques", "Crashes"), "\(mistakes)"),
                    (AppLanguage.text("Tiempo", "Time"), PuzzleTiming.clock(TimeInterval(elapsed)))
                ],
                shareText: AppLanguage.text("Flechazo · \(puzzle.arrows.count) flechas · \(mistakes) choques · \(PuzzleTiming.clock(TimeInterval(elapsed)))",
                                            "Fly Out · \(puzzle.arrows.count) arrows · \(mistakes) crashes · \(PuzzleTiming.clock(TimeInterval(elapsed)))"))
        }
    }
}
#endif
