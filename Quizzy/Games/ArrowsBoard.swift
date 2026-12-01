#if os(iOS) || os(watchOS)
//
//  ArrowsBoard.swift — Flechazo: tablero (dibujo, animaciones y toque), compartido por iPhone y Watch.
//  Las reglas están en `ArrowsModel.swift`; aquí solo se pinta y se traduce el toque a una flecha.
//
//  Cada flecha es una línea gruesa con codos y punta triangular. Al salir, la línea entera avanza
//  por su propio recorrido y sigue recta desde la punta hasta salir del tablero (como un tren por su
//  vía). Al chocar, avanza hasta tocar a la que estorba, que se enciende en rojo, y vuelve.
//

import SwiftUI

struct ArrowFlight: Identifiable, Equatable {
    enum Kind: Equatable { case out, bump(free: Int, blocker: Int) }
    let id = UUID()
    let arrow: Int
    let kind: Kind
    let start: Date

    static let speed: Double = 17          // casillas por segundo al salir
    static let bumpTime: Double = 0.34

    /// Cuánto dura, para quitarla de la lista al acabar.
    func duration(_ p: ArrowPuzzle) -> Double {
        switch kind {
        case .out: return Double(p.arrows[arrow].cells.count + p.ray(arrow).count + 2) / Self.speed
        case .bump: return Self.bumpTime
        }
    }
}

enum ArrowsPalette {
    static let colors: [Color] = [
        Color(red: 0.94, green: 0.46, blue: 0.42), Color(red: 0.95, green: 0.73, blue: 0.36),
        Color(red: 0.37, green: 0.82, blue: 0.69), Color(red: 0.44, green: 0.72, blue: 0.95),
        Color(red: 0.71, green: 0.55, blue: 1.00), Color(red: 0.88, green: 0.48, blue: 0.66),
        Color(red: 0.61, green: 0.80, blue: 0.42), Color(red: 0.85, green: 0.70, blue: 0.55)
    ]
    static let danger = Color(red: 1.0, green: 0.30, blue: 0.27)
}

struct ArrowsBoard: View {
    let run: ArrowsRun
    let flights: [ArrowFlight]
    var hint: Int? = nil
    /// Reloj: líneas algo más gruesas (las casillas miden ~28 pt).
    var compact = false
    let onTap: (Int) -> Void

    private var puzzle: ArrowPuzzle { run.puzzle }

    var body: some View {
        GeometryReader { geo in
            let layout = Layout(size: geo.size, rows: puzzle.rows, cols: puzzle.cols)
            TimelineView(.animation(paused: flights.isEmpty && hint == nil)) { timeline in
                let now = timeline.date
                Canvas { ctx, _ in draw(&ctx, layout: layout, now: now) }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let col = Double((tap.location.x - layout.origin.x) / layout.cell)
                let row = Double((tap.location.y - layout.origin.y) / layout.cell)
                guard row > -0.5, col > -0.5, row < Double(puzzle.rows) + 0.5, col < Double(puzzle.cols) + 0.5 else { return }
                if let i = run.arrow(atRow: row, col: col), !flights.contains(where: { $0.arrow == i && $0.kind == .out }) { onTap(i) }
            })
        }
        .aspectRatio(CGFloat(puzzle.cols) / CGFloat(puzzle.rows), contentMode: .fit)
    }

    struct Layout {
        let cell: CGFloat, origin: CGPoint
        init(size: CGSize, rows: Int, cols: Int) {
            cell = min(size.width / CGFloat(cols), size.height / CGFloat(rows))
            origin = CGPoint(x: (size.width - cell * CGFloat(cols)) / 2, y: (size.height - cell * CGFloat(rows)) / 2)
        }
        func center(_ c: GridCell) -> CGPoint {
            CGPoint(x: origin.x + (CGFloat(c.col) + 0.5) * cell, y: origin.y + (CGFloat(c.row) + 0.5) * cell)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, layout: Layout, now: Date) {
        let cell = layout.cell
        let board = CGRect(x: layout.origin.x, y: layout.origin.y, width: cell * CGFloat(puzzle.cols), height: cell * CGFloat(puzzle.rows))
        // Puntos de la cuadrícula: se ve dónde hay hueco y por dónde saldrá cada flecha.
        for r in 0..<puzzle.rows {
            for c in 0..<puzzle.cols {
                let p = layout.center(GridCell(row: r, col: c))
                let d = max(1.5, cell * 0.07)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)), with: .color(.white.opacity(0.16)))
            }
        }
        var clip = ctx
        clip.clip(to: Path(roundedRect: board.insetBy(dx: -cell * 0.45, dy: -cell * 0.45), cornerRadius: cell * 0.4))

        let blockers = Set(flights.compactMap { f -> Int? in
            if case .bump(_, let b) = f.kind, now.timeIntervalSince(f.start) < ArrowFlight.bumpTime { return b }
            return nil
        })
        for i in puzzle.arrows.indices {
            let flight = flights.last { $0.arrow == i }
            if run.removed.contains(i), flight?.kind != .out { continue }
            var u: Double = 0
            if let f = flight {
                let t = max(0, now.timeIntervalSince(f.start))
                switch f.kind {
                case .out:
                    u = t * ArrowFlight.speed
                    if u > Double(puzzle.arrows[i].cells.count + puzzle.ray(i).count + 1) { continue }
                case .bump(let free, _):
                    if t < ArrowFlight.bumpTime { u = (Double(free) + 0.22) * sin(.pi * t / ArrowFlight.bumpTime) }
                }
            }
            let color = blockers.contains(i) ? ArrowsPalette.danger : ArrowsPalette.colors[puzzle.arrows[i].tint % ArrowsPalette.colors.count]
            drawArrow(i, offset: u, color: color, layout: layout, in: &clip,
                      glow: hint == i ? 0.5 + 0.5 * sin(now.timeIntervalSinceReferenceDate * 6) : nil)
        }
    }

    /// Recorrido de la flecha: su cuerpo, el camino hasta el borde y unas casillas más allá.
    private func track(_ i: Int, layout: Layout) -> [CGPoint] {
        let a = puzzle.arrows[i]
        var pts = a.cells.map(layout.center)
        pts += puzzle.ray(i).map(layout.center)
        var last = pts[pts.count - 1]
        for _ in 0..<(a.cells.count + 2) {
            last = CGPoint(x: last.x + CGFloat(a.dir.dc) * layout.cell, y: last.y + CGFloat(a.dir.dr) * layout.cell)
            pts.append(last)
        }
        return pts
    }

    private func point(_ pts: [CGPoint], _ u: Double) -> CGPoint {
        let k = min(pts.count - 2, max(0, Int(u.rounded(.down))))
        let f = CGFloat(min(1, max(0, u - Double(k))))
        return CGPoint(x: pts[k].x + (pts[k + 1].x - pts[k].x) * f, y: pts[k].y + (pts[k + 1].y - pts[k].y) * f)
    }

    private func drawArrow(_ i: Int, offset u: Double, color: Color, layout: Layout, in ctx: inout GraphicsContext, glow: Double?) {
        let a = puzzle.arrows[i]
        let pts = track(i, layout: layout)
        let len = Double(a.cells.count - 1)
        var line = Path()
        line.move(to: point(pts, u))
        var k = Int(u.rounded(.down)) + 1
        while Double(k) < u + len { line.addLine(to: pts[k]); k += 1 }
        let tip = point(pts, u + len)
        line.addLine(to: tip)

        let cell = layout.cell
        let width = cell * (compact ? 0.24 : 0.2)
        let dx = CGFloat(a.dir.dc), dy = CGFloat(a.dir.dr)
        var head = Path()
        let front = CGPoint(x: tip.x + dx * cell * 0.34, y: tip.y + dy * cell * 0.34)
        let back = CGPoint(x: tip.x - dx * cell * 0.04, y: tip.y - dy * cell * 0.04)
        let half = cell * (compact ? 0.3 : 0.27)
        head.move(to: front)
        head.addLine(to: CGPoint(x: back.x - dy * half, y: back.y + dx * half))
        head.addLine(to: CGPoint(x: back.x + dy * half, y: back.y - dx * half))
        head.closeSubpath()

        if let glow {
            ctx.stroke(line, with: .color(.white.opacity(0.25 + 0.35 * glow)), style: StrokeStyle(lineWidth: width + cell * 0.22, lineCap: .round, lineJoin: .round))
            ctx.fill(head, with: .color(.white.opacity(0.25 + 0.35 * glow)))
            ctx.stroke(head, with: .color(.white.opacity(0.25 + 0.35 * glow)), style: StrokeStyle(lineWidth: cell * 0.2, lineJoin: .round))
        }
        // Sombra corta y la línea con un brillo encima: el mismo «volumen» que las fichas de la app.
        var shadow = ctx
        shadow.translateBy(x: 0, y: cell * 0.05)
        shadow.stroke(line, with: .color(.black.opacity(0.35)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        shadow.fill(head, with: .color(.black.opacity(0.35)))
        ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        ctx.fill(head, with: .color(color))
        ctx.stroke(head, with: .color(color), style: StrokeStyle(lineWidth: cell * 0.06, lineJoin: .round))
        ctx.stroke(line, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: width * 0.3, lineCap: .round, lineJoin: .round))
        // Cola: un remate redondo un poco más grueso, para leer dónde empieza.
        let tail = point(pts, u)
        let r = width * 0.62
        ctx.fill(Path(ellipseIn: CGRect(x: tail.x - r, y: tail.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
    }
}

/// Récord de la partida sin fin (niveles superados), por dispositivo: el del reloj va aparte porque sus tableros son otros.
@MainActor
enum ArrowsRecord {
    private static func key(_ watch: Bool) -> String { watch ? "arrows.endless.best.watch" : "arrows.endless.best" }
    static func best(watch: Bool) -> Int { PuzzleProgress.shared.defaults.integer(forKey: key(watch)) }
    /// Apunta el resultado; `true` si es récord nuevo.
    @discardableResult
    static func note(_ cleared: Int, watch: Bool) -> Bool {
        guard cleared > best(watch: watch) else { return false }
        PuzzleProgress.shared.defaults.set(cleared, forKey: key(watch))
        return true
    }
}

/// Las 3 vidas como corazones (lleno = queda).
struct ArrowsLives: View {
    let lives: Int
    var size: CGFloat = 15
    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<ArrowsEndless.lives, id: \.self) { k in
                Image(systemName: k < lives ? "heart.fill" : "heart")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(k < lives ? ArrowsPalette.danger : .secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppLanguage.text("\(lives) vidas", "\(lives) lives"))
    }
}

extension ArrowsBoard {
    /// Accesibilidad: describe una flecha («flecha 3, 4 casillas, sale hacia arriba desde fila 2, columna 5»).
    static func describe(_ p: ArrowPuzzle, _ i: Int) -> String {
        let a = p.arrows[i]
        let dir = [AppLanguage.text("arriba", "up"), AppLanguage.text("la derecha", "right"),
                   AppLanguage.text("abajo", "down"), AppLanguage.text("la izquierda", "left")][a.dir.rawValue]
        return AppLanguage.text("Flecha de \(a.cells.count) casillas hacia \(dir), punta en fila \(a.head.row + 1), columna \(a.head.col + 1)",
                                "\(a.cells.count)-cell arrow pointing \(dir), tip at row \(a.head.row + 1), column \(a.head.col + 1)")
    }
}
#endif
