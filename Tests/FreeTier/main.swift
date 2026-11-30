
@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) {
        precondition(ok, "FALLA: " + what)
        passed += 1
    }

    static func main() {
        let all = PuzzleKind.allCases
        // 1. Cada día hay exactamente un misterio gratis, y se alternan.
        for day in -3...400 {
            let free = FreeTier.freeMystery(day: day)
            check(free == .murdle || free == .murdoku, "día \(day): misterio gratis válido")
            check(free != FreeTier.freeMystery(day: day + 1), "día \(day): alterna con el siguiente")
            let locked = [PuzzleKind.murdle, .murdoku].filter { FreeTier.isLocked($0, day: day, unlocked: false) }
            check(locked.count == 1 && locked[0] != free, "día \(day): solo el otro misterio con candado")
            check(all.allSatisfy { !FreeTier.isLocked($0, day: day, unlocked: true) }, "día \(day): pagando no hay candados")
            check(all.filter { $0 != .murdle && $0 != .murdoku }.allSatisfy { !FreeTier.isLocked($0, day: day, unlocked: false) },
                  "día \(day): los demás diarios siempre gratis")
            check(FreeTier.todays(all, day: day, unlocked: false).count == all.count - 1, "día \(day): uno menos sin pagar")
            check(FreeTier.todays(all, day: day, unlocked: true) == all, "día \(day): todos pagando, mismo orden")
        }
        // 2. Arcade del día: dentro de rango, rota por todos en `count` días seguidos (también días negativos).
        for count in [1, 9, 10] {
            var seen = Set<Int>()
            for day in 100..<(100 + count) {
                let i = FreeTier.freeArcadeIndex(day: day, count: count)
                check((0..<count).contains(i), "arcade en rango")
                seen.insert(i)
            }
            check(seen.count == count, "\(count) arcades: todos salen en \(count) días")
            check((0..<count).contains(FreeTier.freeArcadeIndex(day: -5, count: count)), "día negativo en rango")
            check(FreeTier.freeArcadeIndex(day: 7, count: count) != FreeTier.freeArcadeIndex(day: 8, count: count) || count == 1,
                  "cambia de un día al siguiente")
        }
        check(FreeTier.freeArcadeIndex(day: 3, count: 0) == 0, "sin arcades no revienta")
        // 3. Sin compra guardada ni gancho, lo gratis es lo gratis.
        UserDefaults.standard.removeObject(forKey: FreeTier.unlockedKey)
        check(!FreeTier.unlocked, "por defecto, sin pagar")
        print("FreeTier PASS (\(passed) comprobaciones)")
    }
}
