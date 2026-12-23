@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) { precondition(ok, "FALLA: " + what); passed += 1 }
    static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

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
        check(abs(hypot(s.vector.dx, s.vector.dy) - 1) < 0.001 && s.vector.dy < -0.7, "diagonal a velocidad 1")
        print("Stick PASS (\(passed) comprobaciones)")
    }
}
