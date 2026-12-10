// Brinco: tinta y mejoras. Mundo de 187×223 (reloj de 42 mm), 60 pasos/s.
import Foundation

var failures = 0, checks = 0
func check(_ ok: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("FAIL [\(line)] \(name)") } else { print("ok   \(name)") }
}

@main struct Runner {
    @MainActor static func main() {
        let size = CGSize(width: 187, height: 223)
        let dt: CGFloat = 1.0 / 60

        // 1. Tinta: recarga de 0,3 s; la triple saca tres chorros.
        do {
            let w = JumpWorld(); w.reset(size: size); w.start()
            check(w.shoot(), "se puede disparar")
            check(!w.shoot(), "no se puede volver a disparar al momento")
            for _ in 0..<19 { _ = w.step(dt: dt) }
            check(w.shoot(), "tras 0,3 s se vuelve a poder")
            // (con muchos cangrejos, alguno puede haber acertado ya y desaparecido)
            check(w.shots.count + w.crabsShot == 2, "dos chorros disparados (\(w.shots.count) en vuelo, \(w.crabsShot) aciertos)")
            w.debugGive(.ink3)
            for _ in 0..<19 { _ = w.step(dt: dt) }
            let before = w.shots.count + w.crabsShot
            w.shoot()
            check(w.shots.count + w.crabsShot - before == 3, "la tinta triple saca tres chorros")
        }
        // 2. Escudo: salva una caída y desaparece; la siguiente caída es el final.
        do {
            let w = JumpWorld(); w.reset(size: size); w.start()
            w.debugGive(.shield)
            w.debugClearPlatforms()
            var events: [JumpWorld.Event] = []
            for _ in 0..<600 {
                let e = w.step(dt: dt)
                if e == .saved || e == .dead { events.append(e) }
                if e == .dead { break }
            }
            check(events.first == .saved, "el escudo salva la primera caída (\(events))")
            check(events.count >= 2 && events[1] == .dead, "la segunda caída acaba la partida")
            check(w.saves == 1 && !w.shield, "el escudo se gasta (salvadas: \(w.saves))")
        }
        // 3. Submarino: sube sin parar ~2,2 s y luego vuelve la gravedad.
        do {
            let w = JumpWorld(); w.reset(size: size); w.start()
            w.debugGive(.sub)
            var lastY = w.py, rising = true
            for _ in 0..<120 { _ = w.step(dt: dt); if w.py <= lastY { rising = false }; lastY = w.py }
            check(rising, "con el submarino sube en cada paso durante 2 s")
            check(w.py > 26 + 1000, "sube más de 1000 pt en 2 s (\(Int(w.py)))")
            for _ in 0..<30 { _ = w.step(dt: dt) }
            // Subiendo puede coger otra mejora; si fue otro submarino, sigue (por eso se mira pickups).
            check(w.subT == 0 || w.pickups > 1, "el submarino se acaba a los 2,2 s (o se cogió otro)")
        }
        // 4. Partidas con el piloto (dispara a los cangrejos que tiene encima) con muchos cangrejos y mejoras.
        var shot = 0, picked = 0, best = 0, hits = 0
        for _ in 0..<12 {
            let w = JumpWorld(); w.reset(size: size); w.start()
            var t: CGFloat = 0
            while t < 120 {
                let dx = w.autopilotTarget() - w.px
                w.px += max(-240 * dt, min(240 * dt, dx))
                w.px = (w.px + size.width).truncatingRemainder(dividingBy: size.width)
                if w.autopilotShouldShoot() { w.shoot() }
                let e = w.step(dt: dt)
                if e == .hit { hits += 1 }
                if e == .dead { break }
                t += dt
            }
            shot += w.crabsShot; picked += w.pickups; best = max(best, w.score)
        }
        check(shot > 10, "el piloto elimina cangrejos con tinta (\(shot) en 12 partidas)")
        check(picked > 5, "se cogen mejoras por el camino (\(picked))")
        check(best > 100, "las partidas avanzan (mejor: \(best) puntos; golpes de cangrejo: \(hits))")
        // 5. Casco: con el casco puesto todo el rato, ningún cangrejo aturde.
        do {
            var hurtSeen = false, killed = 0
            for _ in 0..<6 {
                let w = JumpWorld(); w.reset(size: size); w.start()
                var t: CGFloat = 0
                while t < 90 {
                    if w.helmetT < 1 { w.debugGive(.helmet) }
                    // Sin esquivar: va recto a la rama aunque tenga cangrejo (busca el choque).
                    let goal = w.platforms.filter { $0.y > w.py + 4 && $0.y - w.py < 66 }.min { $0.y < $1.y }
                    if let g = goal { w.px += max(-240 * dt, min(240 * dt, g.x + (g.crab ?? 0) - w.px)) }
                    if w.step(dt: dt) == .dead { break }
                    if w.hurt { hurtSeen = true }
                    t += dt
                }
                killed += w.crabsRammed
            }
            check(killed > 0 && !hurtSeen, "con casco, \(killed) cangrejos chocados y ninguno aturde al pulpo")
        }
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
