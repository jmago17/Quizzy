// Goteras: el fontanero va por puestos. Simula la Corona como en la app (1,8 recorridos/s como mucho).
import Foundation

var failures = 0, checks = 0
func check(_ ok: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("FAIL [\(line)] \(name)") } else { print("ok   \(name)") }
}

@main struct Runner {
    @MainActor static func main() {
        for (label, size) in [("41 mm", CGSize(width: 176, height: 215)), ("49 mm", CGSize(width: 208, height: 248))] {
            let want: [CGFloat] = [15 + 2] + [0.24, 0.41, 0.59, 0.76].map { size.width * $0 } + [size.width - 17]
            check(LeakWorld.crownSteps == 6, "\(label): la Corona va por pasos, uno por puesto")
            // 1. Corona por pasos (input = k/5, lo que da `by: 1`): cada clic es exactamente un puesto.
            for k in 0..<6 {
                let w = LeakWorld(); w.reset(size: size)
                for _ in 0..<60 { _ = w.step(dt: 1.0 / 60, input: CGFloat(k) / 5) }
                check(abs(w.plumberX - want[k]) < 0.5, "\(label): clic \(k) → puesto \(k) en x=\(Int(w.plumberX)) (esperado \(Int(want[k])))")
            }
            // 2. Arrastre con el dedo (continuo): algo desviado del puesto sigue quedando justo debajo.
            for k in 0..<6 {
                let w = LeakWorld(); w.reset(size: size)
                let off: CGFloat = k == 0 ? 0.3 : (k == 5 ? -0.3 : (k % 2 == 0 ? 0.3 : -0.3))
                for _ in 0..<60 { _ = w.step(dt: 1.0 / 60, input: (CGFloat(k) + off) / 5) }
                check(abs(w.plumberX - want[k]) < 0.5, "\(label): arrastre cerca del puesto \(k) → x=\(Int(w.plumberX))")
            }
            // 3. Histéresis: pasada la mitad hacia el siguiente puesto no cambia hasta +0,62.
            do {
                let w = LeakWorld(); w.reset(size: size)      // empieza en el puesto 2
                for _ in 0..<60 { _ = w.step(dt: 1.0 / 60, input: 2.55 / 5) }
                check(abs(w.plumberX - want[2]) < 0.5, "\(label): a 2,55 sigue en el puesto 2")
                for _ in 0..<60 { _ = w.step(dt: 1.0 / 60, input: 2.7 / 5) }
                check(abs(w.plumberX - want[3]) < 0.5, "\(label): a 2,7 pasa al puesto 3")
            }
            // 4. Partidas con el piloto: debería no perder casi nunca.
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
        }
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
