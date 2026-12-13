// Laberinto de bola: generador y física con piloto automático.
import Foundation
import CoreGraphics

var failures = 0, checks = 0
func check(_ ok: Bool, _ name: String) { checks += 1; if ok { print("ok   \(name)") } else { failures += 1; print("FAIL \(name)") } }

struct Played { var won = false; var seconds: CGFloat = 0; var falls = 0; var escaped = false; var inWall = false }

func play(_ level: TiltMazeLevel, limit: CGFloat = 180, sloppy: Bool = false) -> Played {
    var ball = TiltBall(level: level), pilot = TiltPilot(), out = Played()
    let dt: CGFloat = 1.0 / 60
    var rng = SystemRandomNumberGenerator()
    while ball.time < limit {
        var tilt = pilot.tilt(ball: ball, level: level)
        if sloppy { tilt.x += CGFloat.random(in: -0.08...0.08, using: &rng); tilt.y += CGFloat.random(in: -0.08...0.08, using: &rng) }
        let e = ball.step(dt: dt, tilt: tilt, level: level)
        let r = TiltMazeLevel.ballRadius
        if ball.pos.x < r - 0.001 || ball.pos.y < r - 0.001 || ball.pos.x > CGFloat(level.cols) - r + 0.001 || ball.pos.y > CGFloat(level.rows) - r + 0.001 { out.escaped = true }
        // Atravesar paredes: el centro nunca puede quedar dentro de un rectángulo de pared.
        for list in level.wallRects { for w in list where w.contains(ball.pos) { out.inWall = true } }
        if e == .won { out.won = true; break }
    }
    out.seconds = ball.time; out.falls = ball.falls
    return out
}

@main struct Runner {
    static func main() {
        // 1. Generador.
        let a = TiltMazeLevel.make(seed: 20261207), b = TiltMazeLevel.make(seed: 20261207)
        check(a.id == b.id && a.holes == b.holes && a.route == b.route, "determinista por semilla")
        check(TiltMazeLevel.make(mazeID: "m-gen-20261207").id == "m-ball-20261207", "semilla desde el id del Laberinto del día")
        check(a.walls[0][a.start.col] & MazePuzzle.north != 0 && a.walls[a.rows - 1][a.goal.col] & MazePuzzle.south != 0, "entrada y salida cerradas")
        var holeCounts: [Int] = [], badSpot = 0, routeLens: [Int] = []
        for s in 1...400 {
            let l = TiltMazeLevel.make(seed: UInt64(s) * 7919)
            holeCounts.append(l.holes.count); routeLens.append(l.route.count)
            let safe = [l.route.first!, l.route[1], l.route.last!] + l.checkpoints.map { l.route[$0] }
            for h in l.holes { for c in safe where abs(h.center.x - TiltMazeLevel.center(c).x) < 0.5 && abs(h.center.y - TiltMazeLevel.center(c).y) < 0.5 { badSpot += 1 } }
        }
        check(badSpot == 0, "sin agujeros en la entrada, la meta ni las banderas")
        let avg = Double(holeCounts.reduce(0, +)) / Double(holeCounts.count)
        check(holeCounts.min()! >= 3 && avg >= 5, "agujeros por tablero: \(holeCounts.min()!)…\(holeCounts.max()!), media \(String(format: "%.1f", avg)); ruta \(routeLens.min()!)…\(routeLens.max()!) casillas")

        // 2. Física: con el piloto, todos se resuelven sin atravesar paredes.
        var lost: [UInt64] = [], times: [CGFloat] = [], falls = 0, escaped = 0, inWall = 0
        for s in 1...300 {
            let seed = UInt64(s) * 104_729
            let r = play(TiltMazeLevel.make(seed: seed))
            if !r.won { lost.append(seed) } else { times.append(r.seconds) }
            falls += r.falls; if r.escaped { escaped += 1 }; if r.inWall { inWall += 1 }
        }
        times.sort()
        check(lost.isEmpty, "300 tableros resueltos por el piloto (sin resolver: \(lost.prefix(5)))")
        check(escaped == 0 && inWall == 0, "la bola nunca sale ni atraviesa paredes (\(escaped) / \(inWall))")
        if !times.isEmpty { print("     tiempo del piloto: mediana \(Int(times[times.count / 2])) s, peor \(Int(times.last!)) s; caídas totales \(falls)") }

        // 3. Con pulso tembloroso: se cae alguna vez (los agujeros muerden) pero acaba.
        var sl = 0, slw = 0
        for s in 1...60 { let r = play(TiltMazeLevel.make(seed: UInt64(s) * 31), limit: 400, sloppy: true); sl += r.falls; if r.won { slw += 1 } }
        check(slw >= 57, "piloto tembloroso: resuelve \(slw)/60, \(sl) caídas")

        // 4. Agujero, bandera y respawn.
        let l = TiltMazeLevel.make(seed: 99)
        if let h = l.holes.first {
            var ball = TiltBall(level: l)
            ball.pos = h.center
            let e = ball.step(dt: 1.0 / 60, tilt: .zero, level: l)
            var t: CGFloat = 0
            while case .falling = ball.state, t < 2 { _ = ball.step(dt: 1.0 / 60, tilt: .zero, level: l); t += 1.0 / 60 }
            check(e == .fell && ball.falls == 1 && ball.pos == TiltMazeLevel.center(l.start), "caer en un agujero devuelve a la entrada")
            check(l.checkpoints.isEmpty, "sin banderas")
            if let k = l.checkpoints.first {
                var b2 = TiltBall(level: l); b2.pos = TiltMazeLevel.center(l.route[k])
                let e2 = b2.step(dt: 1.0 / 60, tilt: .zero, level: l)
                b2.pos = h.center; _ = b2.step(dt: 1.0 / 60, tilt: .zero, level: l)
                while case .falling = b2.state { _ = b2.step(dt: 1.0 / 60, tilt: .zero, level: l) }
                check(e2 == .checkpoint && b2.pos == TiltMazeLevel.center(l.route[k]), "tras pasar la bandera, se vuelve a ella")
            }
        }
        // 5. Quieta sin inclinación; inclinación extrema recortada.
        var still = TiltBall(level: l); for _ in 0..<120 { _ = still.step(dt: 1.0 / 60, tilt: .zero, level: l) }
        check(still.pos == TiltMazeLevel.center(l.start), "sin inclinar, la bola no se mueve")
        var fast = TiltBall(level: l); for _ in 0..<600 { _ = fast.step(dt: 1.0 / 60, tilt: CGPoint(x: 9, y: 9), level: l) }
        check(hypot(fast.vel.x, fast.vel.y) <= TiltBall.maxSpeed + 0.001, "velocidad con tope")

        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
