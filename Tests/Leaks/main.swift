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
            // 1. Con la Corona algo desviada del centro del puesto, el fontanero sigue quedando justo debajo.
            for k in 0..<6 {
                let w = LeakWorld(); w.reset(size: size)
                for _ in 0..<60 { _ = w.step(dt: 1.0 / 60, input: (CGFloat(k) + 0.5 + 0.3 * (k % 2 == 0 ? 1 : -1)) / 6) }
                let want: [CGFloat] = [15 + 2] + [0.24, 0.41, 0.59, 0.76].map { size.width * $0 } + [size.width - 17]
                check(abs(w.plumberX - want[k]) < 0.5, "\(label): puesto \(k) en x=\(Int(w.plumberX)) (esperado \(Int(want[k])))")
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
        }
        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
