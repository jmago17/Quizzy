@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) { if !ok { print("FALLA: " + what); exit(1) }; passed += 1 }
    static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func main() {
        let f: CGFloat = 1 / 60, w: CGFloat = 402
        // 1. Apoyar no mueve; mover, mueve en proporción; parar el pulgar, para en ese mismo fotograma.
        let s = ArcadeSlide()
        s.move(to: p(90, 700)); check(s.take(width: w, dt: f) == .zero, "apoyar no mueve, sea donde sea")
        s.move(to: p(100, 700)); check(abs(s.take(width: w, dt: f).dx - 16) < 0.1, "10 pt de pulgar, 16 de nave")
        check(s.take(width: w, dt: f) == .zero, "pulgar quieto, nave quieta")
        s.move(to: p(98, 700)); check(s.take(width: w, dt: f).dx < 0, "dar la vuelta responde al instante")
        // 2. Levantar y volver a apoyar en otro sitio no salta.
        s.move(to: p(150, 700)); s.release(); check(s.take(width: w, dt: f) == .zero, "al soltar, para")
        s.move(to: p(300, 200)); check(s.take(width: w, dt: f) == .zero, "volver a apoyar no salta"); s.release()
        // 3. Un latigazo tiene tope y lo que sobra no se queda para después.
        s.move(to: p(0, 0)); s.move(to: p(400, 0)); check(s.take(width: w, dt: f).dx <= ArcadeSlide.limit * f + 0.001, "tope")
        check(s.take(width: w, dt: f) == .zero, "sin resto"); s.release()
        // 4. Vaivén inclinado 25° durante 10 s: vuelve a su sitio, no sube cada vez más.
        var y: CGFloat = 0, early: CGFloat = 0, late: CGFloat = 0
        for i in 0..<600 {
            let u = 45 * sin(Double(i) / 60 * 2 * .pi / 1.3)
            s.move(to: p(200 + u * 0.906, 700 - u * 0.423)); y = max(0, y - s.take(width: w, dt: f).dy)
            if i < 120 { early = max(early, y) } else { late = max(late, y) }
        }
        check(late <= early + 0.5, "no se acumula (\(early) → \(late))")
        // 5. Ganancia: de lado a lado con 250 pt, con topes.
        check(ArcadeSlide.gain(width: 402) == 402 / 250 && ArcadeSlide.gain(width: 320) == 1.6 && ArcadeSlide.gain(width: 1180) == 2.4, "ganancia")
        // 6. Inclinar: postura = sitio, topes, vuelta al centro sin acumular y sin teletransporte.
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
        print("Slide PASS (\(passed) comprobaciones)")
    }
}
