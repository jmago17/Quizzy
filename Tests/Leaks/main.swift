// Goteras: control continuo (el original) con el cubo grande. Simula la Corona como en la app
// (1,8 recorridos/s como mucho).
import Foundation

var failures = 0, checks = 0
func check(_ ok: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("FAIL [\(line)] \(name)") } else { print("ok   \(name)") }
}

@main struct Runner {
    @MainActor static func main() {
        check(LeakWorld.crownSteps == nil, "la Corona vuelve a ser continua (sin pasos)")
        check(LeakWorld.catchReach >= 16 && LeakWorld.bucketHalf >= 13, "cubo grande: boca ±\(Int(LeakWorld.bucketHalf)) pt, recoge a ±\(Int(LeakWorld.catchReach)) pt")
        for (label, size) in [("41 mm", CGSize(width: 176, height: 215)), ("49 mm", CGSize(width: 208, height: 248))] {
            // 1. La Corona fija la posición directamente: de bidón (0) a bidón (1), en línea recta.
            for input in [0, 0.25, 0.5, 0.75, 1] as [CGFloat] {
                let w = LeakWorld(); w.reset(size: size)
                _ = w.step(dt: 1.0 / 60, input: input)
                let want = 17 + input * (size.width - 34)
                check(abs(w.plumberX - want) < 0.5, "\(label): Corona \(input) → x=\(Int(w.plumberX)) (esperado \(Int(want)))")
            }
            // 2. Partidas con el piloto: debería no perder casi nunca.
            var caught = 0, missed = 0, seconds: CGFloat = 0
            for _ in 0..<6 {
                let w = LeakWorld(); w.reset(size: size)
                var x: CGFloat = 0.5, t: CGFloat = 0
                while t < 240 {
                    let want = w.autopilot()
                    x = min(1, max(0, x + max(-1.8 / 60, min(1.8 / 60, want - x))))
                    if w.step(dt: 1.0 / 60, input: x) == .dead { break }
                    t += 1.0 / 60
                }
                caught += w.caught; missed += w.missed; seconds += t
            }
            check(missed <= 6 && caught > 500, "\(label): \(caught) gotas recogidas, \(missed) perdidas en \(Int(seconds)) s de piloto")
            // 3. Margen: una gota que cae a 15 pt del centro del cubo se recoge (con el cubo viejo, no).
            check(LeakWorld.catchReach > 15, "\(label): a 15 pt del centro todavía entra en el cubo")
        }
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
