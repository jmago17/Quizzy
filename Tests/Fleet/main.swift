var failures = 0, checks = 0
func check(_ ok: Bool, _ name: String) {
    checks += 1
    if !ok { failures += 1; print("FAIL \(name)") } else { print("ok   \(name)") }
}

/// Jugador «a ciegas»: dispara en orden de lectura a lo que no es agua sabida ni isla. Sirve de cota: si las
/// pistas no ayudaran, esto sería lo que cuesta.
func blindRounds(_ p: FleetPuzzle) -> Int {
    var s = FleetSession(puzzle: p)
    var r = 0
    while !s.won && r < 20 {
        let water = s.knownWater
        let next = (0..<49).filter { !s.shots.contains($0) && !p.islands.contains($0) && !water.contains($0) }
        s.fire(Array(next.prefix(3))); r += 1
    }
    return r
}

@main struct Runner {
    static func main() {
        let n = 300
        var roundsHist = [Int: Int](), solsHist = [Int: Int](), blind = 0.0
        var rulesOK = true, stableOK = true, cluesOK = true
        var worst = 0.0, total = 0.0
        for s in 1...n {
            let seed = UInt64(s) &* 104_729
            let t0 = Date()
            let p = FleetGenerator.generate(seed: seed)
            let dt = Date().timeIntervalSince(t0); total += dt; worst = max(worst, dt)
            // Reglas: tamaños, rectos, sin islas, sin tocarse.
            if p.ships.map(\.count) != FleetPuzzle.lengths { rulesOK = false }
            for (i, a) in p.ships.enumerated() {
                if a.contains(where: p.islands.contains) { rulesOK = false }
                let rows = Set(a.map(FleetPuzzle.row)), cols = Set(a.map(FleetPuzzle.col))
                if a.count > 1 && rows.count != 1 && cols.count != 1 { rulesOK = false }
                for (j, b) in p.ships.enumerated() where j != i {
                    for c in a where FleetPuzzle.neighbours(c).contains(where: b.contains) { rulesOK = false }
                }
            }
            let c = FleetPuzzle.counts(of: p.shipCells)
            if c.rows != p.rowCounts || c.cols != p.colCounts { cluesOK = false }
            if FleetGenerator.generate(seed: seed) != p { stableOK = false }
            let sols = FleetSolver.solutions(islands: p.islands, rowCounts: p.rowCounts, colCounts: p.colCounts, limit: 100)
            if !sols.contains(p.shipCells) { cluesOK = false }
            solsHist[sols.count, default: 0] += 1
            roundsHist[FleetSolver.autoplay(p, maxRounds: 9), default: 0] += 1
            blind += Double(blindRounds(p))
        }
        print("flotas posibles por tablero:", solsHist.sorted { $0.key < $1.key })
        print("rondas del jugador automático:", roundsHist.sorted { $0.key < $1.key })
        print(String(format: "a ciegas (sin pistas): %.1f rondas de media", blind / Double(n)))
        print(String(format: "generar: %.1f ms de media, %.0f ms el peor", total / Double(n) * 1000, worst * 1000))
        check(rulesOK, "300 tableros: 4 barcos 3-2-2-1 rectos, sin islas, sin tocarse")
        check(cluesOK, "las pistas cuentan las casillas de barco y la flota real es una solución")
        check(stableOK, "misma semilla, mismo tablero")
        check(solsHist.keys.allSatisfy { (3...16).contains($0) }, "siempre entre 3 y 16 flotas posibles (disparar hace falta)")
        check(roundsHist.keys.allSatisfy { $0 <= 4 }, "el jugador automático acaba en ≤ 4 rondas (queda 1 de margen)")
        check(blind / Double(n) > 5, "sin usar las pistas no da tiempo (más de 5 rondas de media)")
        check(worst < 2, "generar < 2 s en el peor caso (Mac, -O)")

        // Sesión: disparar, guardar y recuperar; límites.
        let p = FleetGenerator.generate(seed: 42)
        var s = FleetSession(puzzle: p)
        let water = (0..<49).first { !p.shipCells.contains($0) && !p.islands.contains($0) }!
        check(s.fire([water]), "un disparo al agua vale")
        check(s.outcome(of: water) == .water, "agua es agua")
        check(!s.fire([water]), "repetir casilla no gasta ronda")
        check(!s.fire(Array(p.ships[0])  + [p.ships[3][0]]), "más de 3 disparos no vale")
        if let island = p.islands.first { check(!s.fire([island]), "no se dispara a una isla") }
        s.fire([p.ships[3][0]])
        check(s.outcome(of: p.ships[3][0]) == .sunk(3), "el de 1 casilla se hunde al primer tiro")
        check(FleetPuzzle.neighbours(p.ships[3][0]).allSatisfy { s.knownWater.contains($0) || p.islands.contains($0) },
              "alrededor de un hundido todo es agua sabida")
        let back = FleetSession(puzzle: p, saved: s.encoded)
        check(back == s, "guardar y recuperar la sesión")
        var w = FleetSession(puzzle: p)
        for chunk in stride(from: 0, to: p.shipCells.count, by: 3) {
            w.fire(Array(p.shipCells.sorted()[chunk..<min(chunk + 3, p.shipCells.count)]))
        }
        check(w.won && w.rounds.count == 3, "8 casillas de barco = 3 rondas como mínimo, y se gana")
        var l = FleetSession(puzzle: p)
        let waters = (0..<49).filter { !p.shipCells.contains($0) && !p.islands.contains($0) }
        for r in 0..<5 { l.fire(Array(waters[(r * 3)..<(r * 3 + 3)])) }
        check(l.lost && !l.fire([p.ships[0][0]]), "tras 5 rondas se pierde y no se dispara más")

        print("\(checks - failures)/\(checks) comprobaciones")
        if failures > 0 { exit(1) }
    }
}
