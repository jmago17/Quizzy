#if os(iOS)
//
//  TiltMazeModel.swift — Laberinto de bola (giro de Laberinto, 2026-12-07). Sin UI: tablero, agujeros y física.
//  La vista es `TiltMazeBoard` (MazeGame.swift). Test: `Tests/TiltMaze/run.py` (piloto automático en cientos de
//  semillas: todos se pueden resolver).
//  Unidades: casillas (la casilla (f, c) ocupa x ∈ [c, c+1], y ∈ [f, f+1]); tiempo en segundos; inclinación en g.
//  · Tablero 7×10 propio (de la misma semilla que el del día, otra sal): el de 12×16 es pequeño para una bola.
//  · Entrada y salida se cierran: se empieza en la casilla de entrada y se gana cayendo en el agujero dorado
//    de la casilla de salida.
//  · Agujeros en la ruta: pegados a un lado en los tramos rectos (hay que ir arrimado a la otra pared) y en la
//    esquina exterior de las curvas (se cae quien se pasa). Callejones sin salida: agujero en el centro.
//  · Sin banderas desde el 2026-12-13 (Josu: «más rápido y sin checkpoints»): al caer se vuelve a la entrada.
//    El código de banderas sigue (lista vacía); los agujeros se colocan igual que con ellas para no cambiar
//    los tableros.
//

import Foundation
import CoreGraphics

struct TiltMazeLevel: Sendable {
    struct Hole: Sendable, Equatable { var center: CGPoint; var radius: CGFloat }

    static let ballRadius: CGFloat = 0.18
    static let wallThickness: CGFloat = 0.12
    static let goalRadius: CGFloat = 0.24

    let id: String
    let cols: Int, rows: Int
    let walls: [[UInt8]]
    let start: GridCell, goal: GridCell
    /// Ruta única de la entrada a la salida (laberinto perfecto).
    let route: [GridCell]
    let holes: [Hole]
    /// Índices de `route` con bandera.
    let checkpoints: [Int]
    /// Paredes por casilla dueña (norte y oeste; sur y este solo en el borde), en unidades de casilla.
    let wallRects: [[CGRect]]

    var goalCenter: CGPoint { Self.center(goal) }
    static func center(_ c: GridCell) -> CGPoint { CGPoint(x: CGFloat(c.col) + 0.5, y: CGFloat(c.row) + 0.5) }

    /// Semilla del Laberinto del día (`m-gen-<semilla>`) → su tablero de bola.
    static func make(mazeID: String) -> TiltMazeLevel {
        make(seed: UInt64(mazeID.split(separator: "-").last ?? "") ?? 1)
    }

    static func make(seed: UInt64, cols: Int = 7, rows: Int = 10) -> TiltMazeLevel {
        let maze = MazePuzzle.generate(seed: seed ^ 0x7417_B011, cols: cols, rows: rows)
        var walls = maze.walls
        walls[0][maze.entranceCol] |= MazePuzzle.north
        walls[rows - 1][maze.exitCol] |= MazePuzzle.south
        let start = GridCell(row: 0, col: maze.entranceCol), goal = GridCell(row: rows - 1, col: maze.exitCol)
        let route = Self.route(walls: walls, cols: cols, rows: rows, from: start, to: goal)
        var rng = SeededGenerator(seed: seed &* 0x2545_F491_4F6C_DD1D &+ 77)

        // Sin banderas (2026-12-13). Donde iban (a un tercio y dos tercios de la ruta) sigue sin haber
        // agujeros: así los tableros no cambian.
        let n = route.count
        let checkpoints: [Int] = []
        let formerFlags = n >= 9 ? [n / 3, (2 * n) / 3] : []
        let onRoute = Set(route)

        var holes: [Hole] = []
        // Agujeros en la ruta: ni en las dos primeras casillas, ni en la meta ni en su anterior, ni en banderas,
        // y nunca dos seguidos.
        var lastHole = -10
        let budget = min(10, max(3, n / 3))
        var placed = 0
        for i in 2..<max(2, n - 2) where placed < budget && i - lastHole >= 2 && !formerFlags.contains(i) {
            guard rng.int(100) < 62 else { continue }
            let c = Self.center(route[i])
            let din = CGPoint(x: CGFloat(route[i].col - route[i - 1].col), y: CGFloat(route[i].row - route[i - 1].row))
            let dout = CGPoint(x: CGFloat(route[i + 1].col - route[i].col), y: CGFloat(route[i + 1].row - route[i].row))
            if din == dout {
                // Recto: a un lado del pasillo.
                let side: CGFloat = rng.int(2) == 0 ? 1 : -1
                let perp = CGPoint(x: -din.y * side, y: din.x * side)
                holes.append(Hole(center: CGPoint(x: c.x + perp.x * 0.2, y: c.y + perp.y * 0.2), radius: 0.21))
            } else {
                // Curva: esquina exterior (hacia donde se sigue de largo y lejos de la salida).
                holes.append(Hole(center: CGPoint(x: c.x + (din.x - dout.x) * 0.22, y: c.y + (din.y - dout.y) * 0.22), radius: 0.21))
            }
            lastHole = i; placed += 1
        }
        // Callejones sin salida (fuera de la ruta y lejos de la entrada): unos pocos con agujero central.
        var deadEnds: [GridCell] = []
        for r in 0..<rows {
            for c in 0..<cols {
                let cell = GridCell(row: r, col: c)
                guard !onRoute.contains(cell), r + abs(c - start.col) > 1 else { continue }
                let w = walls[r][c]
                let open = [MazePuzzle.north, MazePuzzle.south, MazePuzzle.east, MazePuzzle.west].filter { w & $0 == 0 }.count
                if open == 1 { deadEnds.append(cell) }
            }
        }
        for cell in rng.shuffled(deadEnds).prefix(min(4, (deadEnds.count + 1) / 2)) {
            holes.append(Hole(center: Self.center(cell), radius: 0.24))
        }

        // Paredes como rectángulos.
        let t = wallThickness, h = t / 2
        var rects = Array(repeating: [CGRect](), count: rows * cols)
        for r in 0..<rows {
            for c in 0..<cols {
                let w = walls[r][c], x = CGFloat(c), y = CGFloat(r)
                var list: [CGRect] = []
                if w & MazePuzzle.north != 0 { list.append(CGRect(x: x - h, y: y - h, width: 1 + t, height: t)) }
                if w & MazePuzzle.west != 0 { list.append(CGRect(x: x - h, y: y - h, width: t, height: 1 + t)) }
                if r == rows - 1, w & MazePuzzle.south != 0 { list.append(CGRect(x: x - h, y: y + 1 - h, width: 1 + t, height: t)) }
                if c == cols - 1, w & MazePuzzle.east != 0 { list.append(CGRect(x: x + 1 - h, y: y - h, width: t, height: 1 + t)) }
                rects[r * cols + c] = list
            }
        }
        return TiltMazeLevel(id: "m-ball-\(seed)", cols: cols, rows: rows, walls: walls, start: start, goal: goal,
                             route: route, holes: holes, checkpoints: checkpoints, wallRects: rects)
    }

    func canMove(from a: GridCell, to b: GridCell) -> Bool {
        guard (0..<rows).contains(b.row), (0..<cols).contains(b.col) else { return false }
        let w = walls[a.row][a.col]
        if b.row == a.row - 1, b.col == a.col { return w & MazePuzzle.north == 0 }
        if b.row == a.row + 1, b.col == a.col { return w & MazePuzzle.south == 0 }
        if b.col == a.col + 1, b.row == a.row { return w & MazePuzzle.east == 0 }
        if b.col == a.col - 1, b.row == a.row { return w & MazePuzzle.west == 0 }
        return false
    }

    /// Ruta (BFS) de `from` a la meta; para la pista.
    func route(from: GridCell) -> [GridCell] { Self.route(walls: walls, cols: cols, rows: rows, from: from, to: goal) }

    static func route(walls: [[UInt8]], cols: Int, rows: Int, from: GridCell, to: GridCell) -> [GridCell] {
        var prev: [GridCell: GridCell] = [:], queue = [from], seen: Set<GridCell> = [from], head = 0
        while head < queue.count {
            let cell = queue[head]; head += 1
            if cell == to { break }
            let w = walls[cell.row][cell.col]
            var next: [GridCell] = []
            if w & MazePuzzle.north == 0, cell.row > 0 { next.append(GridCell(row: cell.row - 1, col: cell.col)) }
            if w & MazePuzzle.south == 0, cell.row < rows - 1 { next.append(GridCell(row: cell.row + 1, col: cell.col)) }
            if w & MazePuzzle.east == 0, cell.col < cols - 1 { next.append(GridCell(row: cell.row, col: cell.col + 1)) }
            if w & MazePuzzle.west == 0, cell.col > 0 { next.append(GridCell(row: cell.row, col: cell.col - 1)) }
            for n in next where !seen.contains(n) { seen.insert(n); prev[n] = cell; queue.append(n) }
        }
        guard seen.contains(to) else { return [] }
        var out = [to], cur = to
        while cur != from, let p = prev[cur] { out.append(p); cur = p }
        return out.reversed()
    }
}

/// La bola: estado y física. Valor simple; la vista lo guarda en un objeto para no reconstruirse.
struct TiltBall {
    enum Event: Equatable { case none, bump(CGFloat), fell, checkpoint, won }
    enum State: Equatable { case rolling, falling(t: CGFloat, into: CGPoint), won }

    /// Aceleración por g de inclinación (casillas/s²), rozamiento (1/s), tope de velocidad y rebote.
    /// 2026-12-13: ×1,5 (antes 24 y 7). Josu: «que vaya más rápido la bola».
    static let accel: CGFloat = 36, friction: CGFloat = 1.4, maxSpeed: CGFloat = 10.5, bounce: CGFloat = 0.3
    static let maxTilt: CGFloat = 0.5
    static let fallTime: CGFloat = 0.55

    var pos: CGPoint
    var vel = CGPoint.zero
    var state = State.rolling
    var falls = 0
    /// Índice en `route` de la última bandera pasada (−1: ninguna, se vuelve a la entrada).
    var checkpoint = -1
    var time: CGFloat = 0

    init(level: TiltMazeLevel) { pos = TiltMazeLevel.center(level.start) }

    var cell: GridCell { GridCell(row: Int(pos.y.rounded(.down)), col: Int(pos.x.rounded(.down))) }

    mutating func respawn(level: TiltMazeLevel) {
        pos = TiltMazeLevel.center(checkpoint >= 0 ? level.route[checkpoint] : level.start)
        vel = .zero
        state = .rolling
    }

    /// Un paso. `tilt` en g (x a la derecha, y hacia abajo de la pantalla), se recorta a `maxTilt`.
    mutating func step(dt: CGFloat, tilt: CGPoint, level: TiltMazeLevel) -> Event {
        time += dt
        switch state {
        case .won: return .none
        case .falling(let t, let into):
            let nt = t + dt
            pos.x += (into.x - pos.x) * min(1, dt * 12); pos.y += (into.y - pos.y) * min(1, dt * 12)
            if nt >= Self.fallTime { respawn(level: level) } else { state = .falling(t: nt, into: into) }
            return .none
        case .rolling: break
        }
        var g = tilt
        let m = hypot(g.x, g.y)
        if m > Self.maxTilt { g.x *= Self.maxTilt / m; g.y *= Self.maxTilt / m }
        vel.x += g.x * Self.accel * dt; vel.y += g.y * Self.accel * dt
        let damp = max(0, 1 - Self.friction * dt)
        vel.x *= damp; vel.y *= damp
        let speed = hypot(vel.x, vel.y)
        if speed > Self.maxSpeed { vel.x *= Self.maxSpeed / speed; vel.y *= Self.maxSpeed / speed }

        // Subpasos: nunca más de 0,06 casillas por subpaso (la pared mide 0,12).
        let steps = max(1, Int((hypot(vel.x, vel.y) * dt / 0.06).rounded(.up)))
        let h = dt / CGFloat(steps)
        var hardest: CGFloat = 0
        for _ in 0..<steps {
            pos.x += vel.x * h; pos.y += vel.y * h
            hardest = max(hardest, collide(level))
        }
        // Que nunca se salga (red de seguridad; el borde está cerrado).
        let r = TiltMazeLevel.ballRadius
        pos.x = min(CGFloat(level.cols) - r, max(r, pos.x)); pos.y = min(CGFloat(level.rows) - r, max(r, pos.y))

        // Meta.
        if hypot(pos.x - level.goalCenter.x, pos.y - level.goalCenter.y) < TiltMazeLevel.goalRadius {
            state = .won; vel = .zero
            return .won
        }
        // Agujeros: cae si el centro de la bola entra en el agujero.
        if let hole = level.holes.first(where: { hypot(pos.x - $0.center.x, pos.y - $0.center.y) < $0.radius }) {
            falls += 1
            state = .falling(t: 0, into: hole.center)
            vel = .zero
            return .fell
        }
        // Banderas (solo hacia delante).
        if let k = level.checkpoints.last(where: { $0 > checkpoint && level.route[$0] == cell }) {
            checkpoint = k
            return .checkpoint
        }
        return hardest > 1.2 ? .bump(hardest) : .none
    }

    /// Choques con las paredes de las 3×3 casillas de alrededor. Devuelve la velocidad normal del golpe más fuerte.
    private mutating func collide(_ level: TiltMazeLevel) -> CGFloat {
        let r = TiltMazeLevel.ballRadius
        let cr = Int(pos.y.rounded(.down)), cc = Int(pos.x.rounded(.down))
        var hardest: CGFloat = 0
        for row in max(0, cr - 1)...min(level.rows - 1, cr + 1) {
            for col in max(0, cc - 1)...min(level.cols - 1, cc + 1) {
                for rect in level.wallRects[row * level.cols + col] {
                    let q = CGPoint(x: min(rect.maxX, max(rect.minX, pos.x)), y: min(rect.maxY, max(rect.minY, pos.y)))
                    var dx = pos.x - q.x, dy = pos.y - q.y
                    var d = hypot(dx, dy)
                    guard d < r else { continue }
                    if d < 1e-6 {
                        // Centro dentro de la pared (no debería pasar): sale por el lado más cercano.
                        let l = pos.x - rect.minX, rt = rect.maxX - pos.x, t = pos.y - rect.minY, b = rect.maxY - pos.y
                        let mn = min(l, rt, t, b)
                        (dx, dy) = mn == l ? (-1, 0) : mn == rt ? (1, 0) : mn == t ? (0, -1) : (0, 1)
                        d = 0
                    } else { dx /= d; dy /= d }
                    pos.x += dx * (r - d); pos.y += dy * (r - d)
                    let vn = vel.x * dx + vel.y * dy
                    if vn < 0 {
                        vel.x -= (1 + Self.bounce) * vn * dx; vel.y -= (1 + Self.bounce) * vn * dy
                        hardest = max(hardest, -vn)
                    }
                }
            }
        }
        return hardest
    }
}

/// Piloto automático (test y capturas DEBUG): sigue la ruta apartándose de los agujeros.
struct TiltPilot {
    private var index = 0
    init() {}

    mutating func tilt(ball: TiltBall, level: TiltMazeLevel) -> CGPoint {
        if case .falling = ball.state { index = max(0, ball.checkpoint); return .zero }
        // Va de punto seguro en punto seguro: solo pasa al siguiente al llegar al actual.
        var target = waypoint(index, level: level)
        if hypot(target.x - ball.pos.x, target.y - ball.pos.y) < 0.2, index < level.route.count - 1 {
            index += 1
            target = waypoint(index, level: level)
        }
        let dx = target.x - ball.pos.x, dy = target.y - ball.pos.y
        // Velocidad deseada hacia el punto (despacio cerca de agujeros), y control proporcional.
        let near = level.holes.contains { hypot($0.center.x - ball.pos.x, $0.center.y - ball.pos.y) < 0.9 }
        let cap: CGFloat = near ? 1.1 : 2.2
        let d = max(0.001, hypot(dx, dy))
        let s = min(cap, d * 3)
        let want = CGPoint(x: dx / d * s, y: dy / d * s)
        return CGPoint(x: (want.x - ball.vel.x) * 0.22, y: (want.y - ball.vel.y) * 0.22)
    }

    /// Centro de la casilla, apartado del agujero que tenga (al lado contrario).
    private func waypoint(_ i: Int, level: TiltMazeLevel) -> CGPoint {
        let c = TiltMazeLevel.center(level.route[i])
        guard let h = level.holes.first(where: { abs($0.center.x - c.x) < 0.5 && abs($0.center.y - c.y) < 0.5 }) else { return c }
        let dx = c.x - h.center.x, dy = c.y - h.center.y, d = max(0.001, hypot(dx, dy))
        return CGPoint(x: c.x + dx / d * 0.14, y: c.y + dy / d * 0.14)
    }
}
#endif
