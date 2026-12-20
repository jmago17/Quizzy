#if os(iOS)
//
//  SudokuGame.swift — Kuizzy (iPhone / iPad)
//  Sudoku (desde 2026-12-06). Reglas y generador en `SudokuModel.swift`.
//  Tablero en un Canvas (un solo dibujo, toques por posición), teclado de números con lo que falta de cada
//  uno, notas, borrar, deshacer y pista (rellena la casilla elegida si está vacía o mal; si no, una que se
//  puede deducir ya). Los números que chocan con su fila, columna o caja se ven en rojo; no se comprueba
//  contra la solución hasta el final (sería regalarlo).
//  «Otro sudoku» (de pago): Fácil, Medio o Rápido (6×6). Lo pide a la portada con `.pzNewSudoku`.
//

import SwiftUI
import Combine

extension Notification.Name {
    /// «Otro sudoku» con nivel (`object` = `SudokuLevel.rawValue`).
    static let pzNewSudoku = Notification.Name("kuizzy.sudoku.new")
}

struct SudokuGame: View {
    let puzzle: SudokuPuzzle
    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var board: SudokuBoard
    @State private var undo: [SudokuBoard] = []
    @State private var selected: Int?
    @State private var notesMode = false
    @State private var elapsed = 0
    @State private var finished = false
    @State private var result: PZResult?
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Niveles que se pueden pedir en «Otro sudoku».
    static let choices: [SudokuLevel] = [.easy, .medium, .quick]

    init(puzzle: SudokuPuzzle) {
        self.puzzle = puzzle
        _board = State(initialValue: SudokuBoard(puzzle: puzzle, saved: PuzzleProgress.shared.found(puzzle.id)))
    }

    private var ink: Color { PZ.sudoku }
    private var n: Int { puzzle.size }

    var body: some View {
        VStack(spacing: PZSpace.md) {
            HStack {
                stat(AppLanguage.text("TIEMPO", "TIME"), PuzzleTiming.clock(TimeInterval(elapsed)))
                Spacer()
                stat(AppLanguage.text("NIVEL", "LEVEL"), "\(n) × \(n) · \(puzzle.level.title)", trailing: true)
            }
            .padding(.horizontal, PZSpace.lg)
            grid
                .padding(.horizontal, PZSpace.md)
            tools
            pad
                .padding(.horizontal, PZSpace.md)
            Spacer(minLength: 0)
        }
        .padding(.top, PZSpace.sm)
        .background(PZGameBackdrop(color: ink))
        .pzGameTitle("Sudoku")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Section(AppLanguage.text("Otro sudoku", "Another sudoku")) {
                        ForEach(Self.choices, id: \.self) { level in
                            Button(level == .quick ? AppLanguage.text("Rápido · 6 × 6", "Quick · 6 × 6") : level.title,
                                   systemImage: FreeTier.unlocked ? "sparkles" : "lock.fill") {
                                NotificationCenter.default.post(name: .pzNewSudoku, object: level.rawValue)
                            }
                        }
                    }
                    Button(AppLanguage.text("Empezar de nuevo", "Start over"), systemImage: "arrow.counterclockwise") { restart() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(AppLanguage.text("Más opciones", "More options"))
            }
            PZHintToolbarItem(kind: .sudoku, isAvailable: !finished, used: progress.hintsUsed(puzzle.id)) { hint() }
        }
        .onAppear {
            elapsed = progress.elapsed(puzzle.id)
            finished = progress.isDone(puzzle.id)
            #if DEBUG
            debugFill()
            #endif
            if selected == nil { selected = board.values.firstIndex(of: 0) }
        }
        .onReceive(tick) { _ in
            guard !finished else { return }
            elapsed += 1
            if elapsed % 5 == 0 { progress.setElapsed(puzzle.id, elapsed) }
        }
        .pzRules(.sudoku)
        .sheet(item: $result) { PZResultSheet(result: $0) }
    }

    private func stat(_ label: String, _ value: String, trailing: Bool = false) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
            Text(label).font(.caption.bold()).foregroundStyle(PZColor.inkSecondary)
            Text(value).font(.title3.bold()).monospacedDigit().foregroundStyle(PZColor.ink)
        }
    }

    // MARK: Tablero

    private var grid: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(n)
            Canvas { ctx, _ in draw(&ctx, cell: cell) }
                .frame(width: side, height: side)
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    let c = Int(tap.location.x / cell), r = Int(tap.location.y / cell)
                    guard (0..<n).contains(r), (0..<n).contains(c) else { return }
                    selected = r * n + c
                    PZHaptics.tick()
                })
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(PZColor.surface)
                        .shadow(color: .black.opacity(0.4), radius: 10, y: 5)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(AppLanguage.text("Tablero de sudoku", "Sudoku board"))
                .accessibilityValue(accessibilityCell)
                .accessibilityAdjustableAction { direction in
                    let i = selected ?? 0
                    selected = direction == .increment ? min(n * n - 1, i + 1) : max(0, i - 1)
                }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var accessibilityCell: String {
        guard let i = selected else { return "" }
        let v = board.values[i]
        let place = AppLanguage.text("Fila \(i / n + 1), columna \(i % n + 1)", "Row \(i / n + 1), column \(i % n + 1)")
        if v == 0 { return place + AppLanguage.text(", vacía", ", empty") }
        return place + ", \(v)" + (puzzle.givens[i] != 0 ? AppLanguage.text(", pista", ", given") : "")
    }

    private func draw(_ ctx: inout GraphicsContext, cell: CGFloat) {
        let sel = selected
        let selValue = sel.map { board.values[$0] } ?? 0
        // Sombreado de fila/columna/caja: de la casilla seleccionada y, si tiene número, de TODAS las casillas con ese
        // mismo número (pedido de Josu, 2026-12-20): lo que queda sin sombrear es donde aún cabe ese número.
        let geometry = SudokuGeometry.of(puzzle.level)
        var peers = sel.map { Set(geometry.peers[$0]) } ?? []
        if selValue != 0 {
            for j in 0..<(n * n) where board.values[j] == selValue { peers.formUnion(geometry.peers[j]) }
        }
        for i in 0..<(n * n) {
            let rect = CGRect(x: CGFloat(i % n) * cell, y: CGFloat(i / n) * cell, width: cell, height: cell)
            let v = board.values[i]
            // Fondo: seleccionada > mismo número > fila/columna/caja.
            if i == sel {
                ctx.fill(Path(rect.insetBy(dx: 1, dy: 1)), with: .color(ink.opacity(0.45)))
            } else if v != 0, v == selValue {
                ctx.fill(Path(rect), with: .color(ink.opacity(0.24)))
            } else if peers.contains(i) {
                ctx.fill(Path(rect), with: .color(.white.opacity(0.06)))
            }
            if v != 0 {
                let given = puzzle.givens[i] != 0
                let clash = puzzle.isWrong(v, at: i)
                let color: Color = clash ? PZColor.danger : (given ? PZColor.ink : ink.mix(with: .white, by: 0.25))
                ctx.draw(Text("\(v)").font(.system(size: cell * 0.58, weight: given ? .bold : .semibold, design: .rounded)).foregroundColor(color),
                         at: CGPoint(x: rect.midX, y: rect.midY))
            } else if board.notes[i] != 0 {
                // Notas en una rejilla de la forma de la caja.
                let br = puzzle.boxRows, bc = puzzle.boxCols
                for d in 1...n where board.notes[i] & (1 << d) != 0 {
                    let k = d - 1
                    let p = CGPoint(x: rect.minX + (CGFloat(k % bc) + 0.5) * cell / CGFloat(bc),
                                    y: rect.minY + (CGFloat(k / bc) + 0.5) * cell / CGFloat(br))
                    ctx.draw(Text("\(d)").font(.system(size: cell * 0.24, weight: .semibold, design: .rounded))
                                .foregroundColor(d == selValue ? ink : PZColor.inkSecondary), at: p)
                }
            }
        }
        // Líneas: finas entre casillas, gruesas entre cajas.
        let side = cell * CGFloat(n)
        var thin = Path(), thick = Path()
        for k in 1..<n {
            let x = CGFloat(k) * cell
            var vline = Path(); vline.move(to: CGPoint(x: x, y: 0)); vline.addLine(to: CGPoint(x: x, y: side))
            if k % puzzle.boxCols == 0 { thick.addPath(vline) } else { thin.addPath(vline) }
            var hline = Path(); hline.move(to: CGPoint(x: 0, y: x)); hline.addLine(to: CGPoint(x: side, y: x))
            if k % puzzle.boxRows == 0 { thick.addPath(hline) } else { thin.addPath(hline) }
        }
        ctx.stroke(thin, with: .color(PZColor.hairline), lineWidth: 1)
        ctx.stroke(thick, with: .color(PZColor.inkTertiary), lineWidth: 2.2)
        if let sel {
            let rect = CGRect(x: CGFloat(sel % n) * cell, y: CGFloat(sel / n) * cell, width: cell, height: cell)
            ctx.stroke(Path(roundedRect: rect.insetBy(dx: 1.5, dy: 1.5), cornerRadius: 3), with: .color(ink), lineWidth: 2)
        }
    }

    // MARK: Botones

    private var tools: some View {
        HStack(spacing: PZSpace.xl) {
            tool("arrow.uturn.backward", AppLanguage.text("Deshacer", "Undo"), on: false, enabled: !undo.isEmpty && !finished) {
                if let last = undo.popLast() { board = last; save() }
            }
            tool("delete.left", AppLanguage.text("Borrar", "Erase"), on: false, enabled: canEdit) {
                guard let i = selected else { return }
                commit { $0.clear(i, puzzle: puzzle) }
            }
            tool(notesMode ? "pencil.circle.fill" : "pencil.circle", AppLanguage.text("Notas", "Notes"), on: notesMode, enabled: !finished) {
                notesMode.toggle()
                PZHaptics.tick()
            }
        }
        .padding(.top, PZSpace.xs)
    }

    private var canEdit: Bool {
        guard !finished, let i = selected else { return false }
        return puzzle.givens[i] == 0
    }

    private func tool(_ symbol: String, _ label: String, on: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 22, weight: .semibold))
                Text(label).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(on ? ink : (enabled ? PZColor.ink : PZColor.inkTertiary))
            .frame(minWidth: 64, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var pad: some View {
        HStack(spacing: 6) {
            ForEach(1...n, id: \.self) { d in
                let left = n - board.placed(d)
                Button { press(d) } label: {
                    VStack(spacing: 1) {
                        Text("\(d)").font(.system(size: n == 9 ? 26 : 30, weight: .semibold, design: .rounded))
                        Text(left > 0 ? "\(left)" : " ").font(.system(size: 10, weight: .semibold)).foregroundStyle(PZColor.inkSecondary)
                    }
                    .foregroundStyle(notesMode ? ink : PZColor.ink)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .pzVolume(PZColor.fill, radius: 10)
                    .opacity(left > 0 || notesMode ? 1 : 0.35)
                }
                .buttonStyle(.plain)
                .disabled(finished)
                .accessibilityLabel(notesMode ? AppLanguage.text("Nota \(d)", "Note \(d)") : "\(d)")
                .accessibilityValue(AppLanguage.text("Faltan \(left)", "\(left) left"))
            }
        }
    }

    // MARK: Jugar

    private func press(_ d: Int) {
        guard canEdit, let i = selected else { return }
        if notesMode {
            guard board.values[i] == 0 else { return }
            commit { $0.toggleNote(d, at: i, puzzle: puzzle) }
            return
        }
        commit { $0.set(d, at: i, puzzle: puzzle) }
        if puzzle.isWrong(board.values[i], at: i) { PZHaptics.warning() }
        if board.isSolved(puzzle) { complete() }
    }

    private func commit(_ change: (inout SudokuBoard) -> Void) {
        var next = board
        change(&next)
        guard next != board else { return }
        undo.append(board)
        if undo.count > 200 { undo.removeFirst() }
        board = next
        PZHaptics.tick()
        save()
    }

    private func save() { progress.setFound(puzzle.id, board.saved) }

    private func restart() {
        progress.reset(puzzle.id)
        board = SudokuBoard(puzzle: puzzle)
        undo = []
        elapsed = 0
        finished = false
        selected = board.values.firstIndex(of: 0)
        pzHaptic()
    }

    /// Pista: la casilla elegida si está vacía o mal; si está bien (o no hay), una que ya se puede deducir.
    private func hint() {
        guard !finished else { return }
        var target: Int?
        if let i = selected, puzzle.givens[i] == 0, board.values[i] != puzzle.solution[i] { target = i }
        if target == nil {
            let correct = board.values.indices.map { board.values[$0] == puzzle.solution[$0] ? board.values[$0] : 0 }
            target = SudokuSolver.nextSingle(correct, geo: SudokuGeometry.of(puzzle.level))
                ?? board.values.indices.first { board.values[$0] != puzzle.solution[$0] }
        }
        guard let i = target else { return }
        progress.addHint(puzzle.id)
        elapsed += PZHintButton.penalty
        progress.setElapsed(puzzle.id, elapsed)
        selected = i
        commit { b in
            b.values[i] = 0
            b.set(puzzle.solution[i], at: i, puzzle: puzzle)
        }
        if board.isSolved(puzzle) { complete() }
    }

    private func complete() {
        finished = true
        let empty = puzzle.givens.filter { $0 == 0 }.count
        let avg = PuzzleTiming.average(kind: .sudoku, itemCount: empty)
        progress.setElapsed(puzzle.id, elapsed)
        progress.recordTime(TimeInterval(elapsed), kind: .sudoku, puzzleID: puzzle.id)
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        PZHaptics.success()
        let hints = progress.hintsUsed(puzzle.id)
        result = PZResult(
            kind: .sudoku,
            didWin: true,
            headline: AppLanguage.text("¡Sudoku resuelto!", "Sudoku solved!"),
            detail: PuzzleTiming.comparison(elapsed: TimeInterval(elapsed), average: avg.seconds, personal: avg.personal, kind: .sudoku),
            metrics: [
                (AppLanguage.text("Nivel", "Level"), puzzle.level.title),
                (AppLanguage.text("Pistas", "Hints"), "\(hints)"),
                (AppLanguage.text("Tiempo", "Time"), PuzzleTiming.clock(TimeInterval(elapsed)))
            ],
            shareText: AppLanguage.text("Kuizzy Sudoku \(n)×\(n) · \(puzzle.level.title) · \(PuzzleTiming.clock(TimeInterval(elapsed)))",
                                        "Kuizzy Sudoku \(n)×\(n) · \(puzzle.level.title) · \(PuzzleTiming.clock(TimeInterval(elapsed)))"))
    }

    #if DEBUG
    /// NR_SUDOKU_FILL=n: rellena n casillas vacías con la solución (capturas), con una nota y un choque de muestra.
    private func debugFill() {
        guard let raw = ProcessInfo.processInfo.environment["NR_SUDOKU_FILL"], let count = Int(raw) else { return }
        var b = SudokuBoard(puzzle: puzzle)
        let empty = puzzle.givens.indices.filter { puzzle.givens[$0] == 0 }
        for i in empty.prefix(count) { b.set(puzzle.solution[i], at: i, puzzle: puzzle) }
        let rest = empty.dropFirst(count)
        // NR_SUDOKU_WRONG=1: un número equivocado (que no se repite) en la primera casilla libre, para la captura.
        if ProcessInfo.processInfo.environment["NR_SUDOKU_WRONG"] != nil, let w = rest.dropFirst(2).first,
           let v = (1...n).first(where: { $0 != puzzle.solution[w] && !puzzle.conflicts($0, at: w, in: b.values) }) {
            b.set(v, at: w, puzzle: puzzle)
        }
        if let a = rest.first { b.toggleNote(puzzle.solution[a], at: a, puzzle: puzzle); b.toggleNote(puzzle.solution[a] % n + 1, at: a, puzzle: puzzle) }
        board = b
        selected = rest.dropFirst().first
        // NR_SUDOKU_SELECT=v: selecciona la primera casilla con el número v (captura del sombreado por número).
        if let v = ProcessInfo.processInfo.environment["NR_SUDOKU_SELECT"].flatMap(Int.init) {
            selected = board.values.firstIndex(of: v) ?? selected
        }
    }
    #endif
}
#endif
