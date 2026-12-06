//
//  WatchSudokuView.swift — Kuizzy Watch
//  Sudoku rápido del reloj (desde 2026-12-06): 4×4 con los números del 1 al 4 (cajas 2×2). Mismas reglas y
//  generador que el iPhone (`SudokuModel.swift`, nivel `.mini`). Tocar una casilla la elige; tocar un número
//  lo pone (otra vez el mismo, lo quita). Un número repetido en su fila, columna o caja se ve en rojo.
//  Sin notas ni pista: en 4×4 no hacen falta.
//

import SwiftUI

struct WatchSudokuView: View {
    let puzzle: SudokuPuzzle
    let onAnother: () -> Void

    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var board: SudokuBoard
    @State private var selected: Int?
    @State private var elapsed = 0
    @State private var finished = false

    init(puzzle: SudokuPuzzle, onAnother: @escaping () -> Void) {
        self.puzzle = puzzle
        self.onAnother = onAnother
        _board = State(initialValue: SudokuBoard(puzzle: puzzle, saved: PuzzleProgress.shared.found(puzzle.id)))
    }

    private var tint: Color { WTheme.color(.sudoku) }
    private var n: Int { puzzle.size }

    var body: some View {
        Group {
            if finished {
                ScrollView {
                    WResultPanel(kind: .sudoku, won: true,
                                 headline: AppLanguage.text("¡Resuelto!", "Solved!"),
                                 detail: AppLanguage.text("En \(wTime(elapsed))", "In \(wTime(elapsed))"),
                                 onAnother: onAnother)
                }
            } else {
                VStack(spacing: 5) {
                    grid
                    HStack(spacing: 4) {
                        ForEach(1...n, id: \.self) { d in
                            Button { press(d) } label: {
                                WTile(fill: WTheme.fill) {
                                    Text("\(d)").font(.system(size: 19, weight: .bold, design: .rounded)).foregroundStyle(WTheme.ink)
                                }
                            }
                            .buttonStyle(.plain)
                            .frame(height: 32)
                            .opacity(board.placed(d) < n ? 1 : 0.4)
                            .accessibilityLabel("\(d)")
                        }
                    }
                }
                .padding(.horizontal, 4)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .navigationTitle(finished ? "" : wTime(elapsed))
        .wClock(puzzle.id, running: !finished, elapsed: $elapsed)
        .onAppear {
            elapsed = progress.elapsed(puzzle.id)
            finished = progress.isDone(puzzle.id)
            #if DEBUG
            // QW_SUDOKU_FILL=n: n casillas resueltas (capturas).
            if let raw = ProcessInfo.processInfo.environment["QW_SUDOKU_FILL"], let k = Int(raw) {
                for i in puzzle.givens.indices.filter({ puzzle.givens[$0] == 0 }).prefix(k) { board.set(puzzle.solution[i], at: i, puzzle: puzzle) }
            }
            #endif
            if selected == nil { selected = board.values.firstIndex(of: 0) }
        }
    }

    private var grid: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(n)
            ZStack(alignment: .topLeading) {
                ForEach(0..<(n * n), id: \.self) { i in
                    cellView(i)
                        .frame(width: cell - 2, height: cell - 2)
                        .position(x: (CGFloat(i % n) + 0.5) * cell, y: (CGFloat(i / n) + 0.5) * cell)
                        .onTapGesture { selected = i; WHaptics.tick() }
                }
                // Cruz gruesa entre cajas 2×2.
                Path { p in
                    p.move(to: CGPoint(x: side / 2, y: 0)); p.addLine(to: CGPoint(x: side / 2, y: side))
                    p.move(to: CGPoint(x: 0, y: side / 2)); p.addLine(to: CGPoint(x: side, y: side / 2))
                }
                .stroke(WTheme.inkTertiary, lineWidth: 2)
                .allowsHitTesting(false)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func cellView(_ i: Int) -> some View {
        let v = board.values[i]
        let given = puzzle.givens[i] != 0
        let clash = !given && puzzle.conflicts(v, at: i, in: board.values)
        let isSel = i == selected
        return WTile(fill: isSel ? tint.opacity(0.55) : (given ? WTheme.surface : WTheme.fill), stroke: isSel ? tint : WTheme.hairline, radius: 5) {
            Text(v == 0 ? "" : "\(v)")
                .font(.system(size: 20, weight: given ? .heavy : .semibold, design: .rounded))
                .foregroundStyle(clash ? WTheme.danger : (given ? WTheme.ink : tint.mix(with: .white, by: 0.35)))
        }
        .accessibilityLabel(AppLanguage.text("Fila \(i / n + 1), columna \(i % n + 1)", "Row \(i / n + 1), column \(i % n + 1)"))
        .accessibilityValue(v == 0 ? AppLanguage.text("vacía", "empty") : "\(v)")
    }

    private func press(_ d: Int) {
        guard let i = selected, puzzle.givens[i] == 0, !finished else { WHaptics.error(); return }
        board.set(d, at: i, puzzle: puzzle)
        progress.setFound(puzzle.id, board.saved)
        if board.values[i] != 0, puzzle.conflicts(d, at: i, in: board.values) { WHaptics.warning() } else { WHaptics.tick() }
        if board.isSolved(puzzle) {
            finished = true
            progress.setElapsed(puzzle.id, elapsed)
            progress.markDone(puzzle.id)
            WHaptics.success()
        } else if board.values[i] != 0, let next = nextEmpty(after: i) {
            selected = next
        }
    }

    /// Tras poner un número, salta a la siguiente casilla vacía (en 4×4 ahorra muchos toques).
    private func nextEmpty(after i: Int) -> Int? {
        let order = Array((i + 1)..<(n * n)) + Array(0..<i)
        return order.first { board.values[$0] == 0 }
    }
}
