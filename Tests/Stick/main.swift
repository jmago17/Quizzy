@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) { if !ok { print("FALLA: " + what); exit(1) }; passed += 1 }
    static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// 10 s de vaivén de ±45 pt a 120 Hz, con algo de arco y temblor. Devuelve lo más que se separa del borde de abajo.
    static func climb(tilt: Double) -> CGFloat {
        let s = ArcadeStick(), a = tilt * .pi / 180, start = p(200, 780)
        var y: CGFloat = 0, top: CGFloat = 0
        for i in 0..<1200 {
            let t = Double(i) / 120, u = 45 * sin(t * 2 * .pi / 1.3), arc = u * u / 720
            s.move(from: start, to: p(start.x + u * cos(a), start.y - u * sin(a) + arc + 1.2 * sin(t * 37)), rest: start)
            y = max(0, y - s.vector.dy * 170 / 120); top = max(top, y)
        }
        return top
    }

    static func main() {
        let rest = p(200, 780), far = p(90, 600)
        // 1. En cualquier sitio: parado al apoyar, a fondo con 32 pt.
        let a = ArcadeStick(horizontal: true)
        a.move(from: far, to: far, rest: rest); check(a.vector.dx == 0, "al apoyar no se mueve")
        a.move(from: far, to: p(far.x + 3, far.y), rest: rest); check(a.vector.dx == 0, "un temblor de 3 pt no mueve")
        a.move(from: far, to: p(far.x + 16, far.y), rest: rest); check((0.3...0.5).contains(a.vector.dx), "medio recorrido, media marcha (\(a.vector.dx))")
        a.move(from: far, to: p(far.x + 32, far.y), rest: rest); check(a.vector.dx > 0.999, "a fondo con 32 pt")
        // 2. Un eje: que el pulgar baje no quita fuerza (antes sí).
        a.move(from: far, to: p(far.x + 32, far.y + 60), rest: rest); check(a.vector.dx > 0.999 && a.vector.dy == 0, "bajar el pulgar no frena")
        // 3. La base sigue al pulgar: desde muy lejos, dar la vuelta cuesta 32 pt para parar y 64 para ir a fondo.
        a.move(from: far, to: p(far.x + 150, far.y), rest: rest)
        a.move(from: far, to: p(far.x + 118, far.y), rest: rest); check(abs(a.vector.dx) < 0.001, "32 pt atrás, para")
        a.move(from: far, to: p(far.x + 86, far.y), rest: rest); check(a.vector.dx < -0.999, "64 pt atrás, a fondo al otro lado")
        a.release(); check(a.vector.dx == 0, "al soltar, para")
        // 4. Tocar un lado del joystick dibujado empuja ya hacia ese lado; tocar cerca de su centro, no.
        a.move(from: p(235, 785), to: p(235, 785), rest: rest); check(a.vector.dx > 0.9, "tocar la derecha del dibujo mueve a la derecha"); a.release()
        a.move(from: p(165, 775), to: p(165, 775), rest: rest); check(a.vector.dx < -0.9, "y la izquierda, a la izquierda"); a.release()
        a.move(from: p(210, 790), to: p(210, 790), rest: rest); check(a.vector.dx == 0, "cerca del centro, parado")
        // 5. Dos ejes (Escuadrón): la diagonal no va más rápida.
        let s = ArcadeStick()
        s.move(from: far, to: p(far.x + 100, far.y - 100), rest: rest)
        check(abs(hypot(s.vector.dx, s.vector.dy) - 1) < 0.001 && s.vector.dy < -0.6, "diagonal a velocidad 1 (\(s.vector))")
        s.release()
        s.move(from: far, to: p(far.x, far.y - 32), rest: rest); check(s.vector.dy < -0.999 && abs(s.vector.dx) < 0.001, "recto arriba, a fondo"); s.release()
        s.move(from: far, to: p(far.x, far.y + 32), rest: rest); check(s.vector.dy > 0.999, "recto abajo, a fondo"); s.release()
        s.move(from: far, to: p(far.x, far.y - 7), rest: rest); check(s.vector.dy == 0, "7 pt arriba no mueven"); s.release()
        s.move(from: p(204, 745), to: p(204, 745), rest: rest); check(s.vector == .zero, "apoyar por encima del centro no lanza el avión"); s.release()
        s.move(from: p(235, 755), to: p(235, 755), rest: rest); check(s.vector.dx > 0.9 && s.vector.dy == 0, "tocar arriba a la derecha: solo derecha"); s.release()
        // 6. Barrer de lado a lado con el pulgar inclinado no hace subir el avión, que descansa en el borde de abajo.
        for tilt in [-25.0, -15, 0, 15, 25] {
            let up = climb(tilt: tilt)
            print("  barrido a \(Int(tilt))°: sube \(Int(up)) pt"); check(up < 3, "barrido a \(tilt)°: sube \(up)")
        }
        // 7. Yendo a fondo de lado, un empujón hacia arriba sí cuenta.
        s.move(from: far, to: p(far.x + 32, far.y), rest: rest)
        for i in 1...12 { s.move(from: far, to: p(far.x + 32, far.y - CGFloat(i) * 3), rest: rest) }
        check(s.vector.dy < -0.5, "de lado y luego arriba, sube (\(s.vector))"); s.release()
        // 8. Diagonales a propósito, arrastrando poco a poco y en pocos saltos: suben de verdad.
        for steps in [3, 12, 60] {
            for side in [CGFloat(-1), 1] {
                for i in 0...steps { let u = 60 * CGFloat(i) / CGFloat(steps); s.move(from: far, to: p(far.x + side * u, far.y - u), rest: rest) }
                check(s.vector.dy < -0.55 && s.vector.dx * side > 0.55, "diagonal en \(steps) pasos (\(s.vector))"); s.release()
            }
        }
        // 9. Inclinar: postura = sitio, topes, vuelta al centro sin acumular y sin teletransporte.
        check(TiltAim.target(roll: 0, pitch: 0) == p(0.5, 0.75), "en reposo, al centro")
        check(TiltAim.target(roll: 18, pitch: -18) == p(1, 0) && TiltAim.target(roll: -18, pitch: 6) == p(0, 1), "18° a cada borde, 6° atrás abajo")
        check(TiltAim.target(roll: 80, pitch: -80) == p(1, 0), "pasarse no se sale")
        check(TiltAim.delta(-175, 175) == 10 && TiltAim.delta(175, -175) == -10, "boca abajo no da un salto de 350°")
        var x: CGFloat = 0.5, fastest: CGFloat = 0, arrived = 0
        for i in 1...60 { let n = TiltAim.ease(x, to: 1, dt: 1 / 60); fastest = max(fastest, n - x); x = n; if arrived == 0, x > 0.95 { arrived = i } }
        check(fastest <= 3.5 / 60 + 0.0001 && (6...18).contains(arrived), "del centro al borde en 0,1–0,3 s (\(arrived) fotogramas)")
        var top: CGFloat = 0
        for i in 0..<1200 { x = TiltAim.ease(x, to: TiltAim.target(roll: 0.6 * sin(CGFloat(i) * 0.9), pitch: 0).x, dt: 1 / 60); if i > 60 { top = max(top, abs(x - 0.5)) } }
        check(top < 0.01, "el temblor de la mano (0,6°) no se nota (\(top))")
        print("Stick PASS (\(passed) comprobaciones)")
    }
}
