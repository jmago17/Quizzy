@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) { precondition(ok, "FALLA: " + what); passed += 1 }
    static let dt: CGFloat = 1.0 / 60

    static func point(_ i: Int, _ s: CGSize) -> CGPoint { CGPoint(x: s.width * (i % 2 == 0 ? 0.2 : 0.8), y: s.height * (i < 2 ? 0.3 : 0.85)) }
    /// Avanza hasta que toca repetir; devuelve lo que ha sonado.
    static func watch(_ w: EchoWorld, _ heard: () -> [Int]) -> [Int] {
        let from = heard().count
        var n = 0
        while w.phase != .listen { _ = w.step(dt: dt, input: 0.5); n += 1; check2(n < 60 * 60, "la secuencia acaba") }
        return Array(heard().dropFirst(from))
    }
    static func check2(_ ok: Bool, _ what: String) { precondition(ok, "FALLA: " + what) }

    static func main() {
        for size in [CGSize(width: 176, height: 215), CGSize(width: 208, height: 248), CGSize(width: 211, height: 257)] {
            var log: [Int] = []
            let w = EchoWorld()
            w.onTone = { log.append($0) }
            w.reset(size: size)
            for i in 0..<4 { check(w.tile(at: point(i, size)) == i, "tecla \(i) bajo su cuarto de pantalla") }
            check(w.tile(at: CGPoint(x: 26, y: 20)) == nil, "el botón de salir no pulsa ninguna tecla")
            var last: [Int] = [], run3 = false
            for round in 1...20 {
                let shown = watch(w) { log }
                check2(shown == w.sequence && shown.count == round, "ronda \(round): suena la secuencia entera")
                check2(Array(shown.dropLast()) == last, "ronda \(round): crece por el final")
                last = shown
                if round > 2, Set(shown.suffix(3)).count == 1 { run3 = true }
                // Un toque durante la muestra no cuenta (se prueba en la siguiente); se repite bien.
                for i in shown {
                    w.press(true, at: point(i, size)); check2(w.lit == i, "se enciende la pulsada")
                    _ = w.step(dt: dt, input: 0.5); w.press(false, at: .zero); check2(w.lit == nil, "se apaga al soltar")
                }
                check2(w.score == round, "puntos = rondas")
                w.press(true, at: point(0, size)); check2(w.score == round && w.phase == .pause, "entre rondas no se pulsa"); w.press(false, at: .zero)
            }
            check(true, "20 rondas seguidas"); check(!run3, "nunca tres iguales seguidas")
            // Un fallo acaba la partida y conserva los puntos.
            let shown = watch(w) { log }
            w.press(true, at: point((shown[0] + 1) % 4, size)); w.press(false, at: .zero)
            check(w.phase == .fail && log.last == -1, "tecla equivocada = fallo")
            var dead = false
            for _ in 0..<200 where !dead { if case .dead = w.step(dt: dt, input: 0.5) { dead = true } }
            check(dead && w.score == 20, "se acaba con 20")
            // Quedarse quieto también acaba.
            w.reset(size: size); check(w.score == 0 && w.sequence.isEmpty, "otra vez empieza de cero")
            _ = watch(w) { log }
            dead = false; var steps = 0
            while !dead, steps < 60 * 20 { if case .dead = w.step(dt: dt, input: 0.5) { dead = true }; steps += 1 }
            check(dead && CGFloat(steps) * dt > EchoWorld.patience, "sin tocar, se acaba a los \(EchoWorld.patience) s")
        }
        check((1...60).allSatisfy { EchoWorld.onTime(round: $0) + EchoWorld.gapTime(round: $0) >= 0.31 }, "los toques nunca van a menos de 0,31 s")
        check(EchoWorld.onTime(round: 12) < EchoWorld.onTime(round: 1), "acelera")
        // El piloto (capturas) llega a la 7.ª y falla.
        let w = EchoWorld(); w.reset(size: CGSize(width: 208, height: 248))
        var dead = false, n = 0
        while !dead, n < 60 * 120 { _ = w.autopilot(); if case .dead = w.step(dt: dt, input: 0.5) { dead = true }; n += 1 }
        check(dead && w.score == 6, "piloto: 6 rondas")
        // iPhone (2026-12-23): tablero cuadrado centrado en un lienzo alto; fuera de él no se pulsa nada.
        let q = EchoWorld(), side = CGRect(x: 10, y: 150, width: 200, height: 200)
        q.frame = side
        q.reset(size: CGSize(width: 220, height: 478))
        for i in 0..<4 { check(q.tile(at: CGPoint(x: side.minX + (i % 2 == 0 ? 50 : 150), y: side.minY + (i < 2 ? 50 : 150))) == i, "iPhone: tecla \(i)") }
        check(q.tile(at: CGPoint(x: 100, y: 400)) == nil && q.tile(at: CGPoint(x: 100, y: 100)) == nil, "iPhone: fuera del tablero, nada")
        var fell = false, k = 0
        while !fell, k < 60 * 120 { _ = q.autopilot(); if case .dead = q.step(dt: dt, input: 0.5) { fell = true }; k += 1 }
        check(fell && q.score == 6, "iPhone: el piloto juega igual")
        print("Echo PASS (\(passed) comprobaciones)")
    }
}
