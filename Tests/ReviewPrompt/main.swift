
@main
struct Checks {
    static var passed = 0
    static func check(_ ok: Bool, _ what: String) {
        precondition(ok, "FALLA: " + what)
        passed += 1
    }

    static func main() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func ask(_ log: [String], asked: String? = nil, last: Date? = nil) -> Bool {
            ReviewRule.shouldAsk(log: log, askedVersion: asked, version: "1.1", lastAsk: last, now: now)
        }
        let oneDay = ["a|2026-12-01", "b|2026-12-01", "c|2026-12-01", "d|2026-12-01", "e|2026-12-01"]
        let twoDays = Array(oneDay.dropLast()) + ["a|2026-12-02"]

        // 1. Registro: sin repetidos y con tope.
        var log: [String] = []
        for w in oneDay + oneDay { log = ReviewRule.adding(w, to: log) }
        check(log == oneDay, "reabrir un resultado no cuenta dos veces")
        var long: [String] = []
        for i in 0..<100 { long = ReviewRule.adding("g|día\(i)", to: long) }
        check(long.count == ReviewRule.kept && long.last == "g|día99", "tope de victorias recordadas")
        check(ReviewRule.days(in: oneDay) == 1 && ReviewRule.days(in: twoDays) == 2, "días distintos")

        // 2. Umbrales.
        check(!ask([]), "sin victorias no se pide")
        check(!ask(oneDay), "cinco victorias el mismo día: aún no")
        check(!ask(Array(twoDays.dropFirst())), "cuatro victorias en dos días: aún no")
        check(ask(twoDays), "cinco victorias en dos días: se pide")

        // 3. Una vez por versión y con descanso entre peticiones.
        check(!ask(twoDays, asked: "1.1"), "ya pedido en esta versión")
        check(!ask(twoDays, asked: "1.0", last: now.addingTimeInterval(-119 * 86_400)), "versión nueva pero pedido hace poco")
        check(ask(twoDays, asked: "1.0", last: now.addingTimeInterval(-121 * 86_400)), "versión nueva y pasado el descanso")
        print("ReviewPrompt: \(passed) comprobaciones OK")
    }
}
