
@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) {
        precondition(ok, "FALLA: " + what)
        passed += 1
    }

    static func main() {
        // 1. Arcade del día: dentro de rango, rota por todos en `count` días seguidos (también días negativos).
        for count in [1, 5, 9, 12] {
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
        // 2. Sin compra guardada ni gancho, lo gratis es lo gratis.
        UserDefaults.standard.removeObject(forKey: FreeTier.unlockedKey)
        check(!FreeTier.unlocked, "por defecto, sin pagar")
        print("FreeTier PASS (\(passed) comprobaciones)")
    }
}
