// Partidas simuladas de Marcianitos (reloj e iPhone).
import Foundation

var failures = 0
var checks = 0
func check(_ ok: @autoclosure () -> Bool, _ name: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("FAIL [\(line)] \(name)") } else { print("ok   \(name)") }
}

func makeWorld(phone: Bool, size: CGSize) -> AlienWorld {
    let w = AlienWorld()
    if phone { w.big = true; w.entries = true; w.extras = true; w.drawsHUD = false; w.speedScale = 1.6; w.topInset = 73 / 1.55; w.bottomInset = 144 / 1.55 }
    w.reset(size: size)
    return w
}

struct Run { var seconds: CGFloat = 0; var maxWave = 1; var mothersSeen = 0; var mothersDown = 0; var hits = 0; var draws = 0; var dead = false; var shooters = 0; var maxDivers = 0 }

/// Juega con el piloto (el mando va como en la app: 1,8 anchos/s como mucho).
@MainActor func play(_ world: AlienWorld, size: CGSize, seconds: CGFloat, render: Bool = false, untilWave: Int? = nil) -> Run {
    var run = Run(), x: CGFloat = 0.5, t: CGFloat = 0, frame = 0, motherOn = false
    let dt: CGFloat = 1.0 / 60
    while t < seconds {
        let want = world.autopilot()
        x = min(1, max(0, x + max(-1.8 * dt, min(1.8 * dt, want - x))))
        if world.step(dt: dt, input: x) == .dead { run.dead = true; break }
        t += dt; frame += 1
        run.maxWave = max(run.maxWave, world.wave)
        if (world.mother != nil) != motherOn { motherOn.toggle(); if motherOn { run.mothersSeen += 1 } }
        let c = world.census
        run.shooters = max(run.shooters, c.shooters); run.maxDivers = max(run.maxDivers, c.dive)
        if render, frame % 30 == 0 {
            let r = ImageRenderer(content: Canvas { ctx, s in var g = ctx; world.draw(&g, size: s) }.frame(width: size.width, height: size.height))
            if r.cgImage != nil { run.draws += 1 }
        }
        if let w = untilWave, world.wave >= w { break }
    }
    run.seconds = t; run.mothersDown = world.mothersDown; run.hits = world.hitsTaken
    return run
}

@main struct Runner {
    @MainActor static func main() {
        let watch = CGSize(width: 187, height: 223), phone = CGSize(width: 260, height: 564)

        // 1. Reloj: opciones apagadas → la formación de siempre (6×4), sin entradas ni nodriza.
        unsetenv("QW_GOD"); unsetenv("QW_WAVE")
        let w = makeWorld(phone: false, size: watch)
        check(w.enemyCount == 24 && w.census.slot == 24 && w.census.enter == 0, "reloj: oleada 1 = bloque de 24 en su sitio (\(w.enemyCount))")
        setenv("QW_GOD", "1", 1)
        let wr = play(makeWorld(phone: false, size: watch), size: watch, seconds: 240, render: true)
        check(wr.mothersSeen == 0 && wr.shooters == 0, "reloj: ni nodriza ni tiradores")
        check(wr.maxWave >= 4, "reloj: el piloto avanza oleadas (\(wr.maxWave) en \(Int(wr.seconds)) s, \(wr.hits) golpes)")
        check(wr.draws > 0, "reloj: se dibuja (\(wr.draws) fotogramas)")

        // 2. iPhone: entrada en vuelo y formación grande.
        let p = makeWorld(phone: true, size: phone)
        check(p.enemyCount == 50 && p.census.enter == 50, "iPhone: oleada 1 = 50 marcianos entrando en vuelo")
        _ = play(p, size: phone, seconds: 5.5)
        check(p.census.enter == 0, "iPhone: a los 5,5 s todos han llegado a su sitio (quedan \(p.census.enter) entrando)")

        // 3. iPhone con QW_GOD: oleadas, tiradores, escuadrillas y la nodriza (oleada 5), que cae.
        let pr = play(makeWorld(phone: true, size: phone), size: phone, seconds: 420, render: true, untilWave: 6)
        check(pr.maxWave >= 6, "iPhone: llega a la oleada 6 (\(pr.maxWave) en \(Int(pr.seconds)) s, \(pr.hits) golpes)")
        check(pr.shooters > 0, "iPhone: hay tiradores (\(pr.shooters) a la vez como mucho)")
        check(pr.maxDivers >= 2, "iPhone: picados en escuadrilla (hasta \(pr.maxDivers) a la vez)")
        check(pr.mothersSeen == 1 && pr.mothersDown == 1, "iPhone: nodriza en la oleada 5 y derribada")
        check(pr.draws > 0, "iPhone: se dibuja (\(pr.draws) fotogramas)")
        setenv("QW_WAVE", "10", 1)
        let m = play(makeWorld(phone: true, size: phone), size: phone, seconds: 240, untilWave: 11)
        check(m.mothersDown == 1, "iPhone: la 2.ª nodriza (oleada 10) también cae, en \(Int(m.seconds)) s")
        unsetenv("QW_WAVE")

        // 3b. Curva del iPhone: una novedad por oleada y sin saltos (la 2.ª triplicaba a la 1.ª y la 4.ª daba 7 golpes/min).
        func at(_ wave: Int) -> AlienWorld { setenv("QW_WAVE", "\(wave)", 1); defer { unsetenv("QW_WAVE") }; return makeWorld(phone: true, size: phone) }
        check(at(2).census.shooters == 0 && at(3).census.shooters == 1 && at(9).census.shooters == 4, "iPhone: tiradores desde la oleada 3, 4 en la 9")
        check(at(5).mother?.maxHP == 60 && at(10).mother?.maxHP == 110, "iPhone: la primera nodriza tiene menos casco (60) que la segunda (110)")
        func rate(_ wave: Int) -> Double {
            var hits = 0, time: CGFloat = 0
            for _ in 0..<120 { let r = play(at(wave), size: phone, seconds: 150, untilWave: wave + 1); hits += r.hits; time += r.seconds }
            return Double(hits) / Double(time) * 60
        }
        let r2 = rate(2), r4 = rate(4), r9 = rate(9)
        check(r2 < 3.6 && r4 < 5.5 && r9 > r4, String(format: "iPhone: golpes/min del piloto en las oleadas 2, 4 y 9: %.1f, %.1f, %.1f", r2, r4, r9))

        // 4. Sin inmortalidad: el piloto (torpe) pierde, pero no al instante. Informativo + mínimo.
        unsetenv("QW_GOD")
        var lasted: [Int] = [], waves: [Int] = []
        for _ in 0..<6 {
            let r = play(makeWorld(phone: true, size: phone), size: phone, seconds: 600)
            lasted.append(Int(r.seconds)); waves.append(r.maxWave)
        }
        check(lasted.min()! >= 20, "iPhone sin trampas: el piloto dura \(lasted.sorted()) s, oleadas \(waves.sorted())")

        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
