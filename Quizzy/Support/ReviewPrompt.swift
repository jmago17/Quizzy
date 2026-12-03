//
//  ReviewPrompt.swift — Kuizzy
//  Pide la valoración de la App Store (desde 2026-12-03; la ficha tenía 0 valoraciones).
//
//  Cuándo: al cerrarse la hoja de resultado de una partida GANADA, si el jugador no ha pedido ir a otro juego,
//  y solo cuando ya lleva `minWins` victorias repartidas en `minDays` días distintos. Una vez por versión y con
//  `cooldownDays` entre peticiones. Apple, además, no enseña el aviso más de 3 veces al año y decide si sale.
//
//  `ReviewRule` son reglas puras (test en `Tests/ReviewPrompt`); `ReviewPrompt` guarda la cuenta y llama a StoreKit.
//  En DEBUG no pide nada salvo con `NR_REVIEW=1` (en el simulador el aviso sale siempre y ensuciaría las capturas).
//  En TestFlight el sistema no lo enseña nunca: solo se ve en la versión de la tienda.
//

import Foundation

enum ReviewRule {
    static let minWins = 5
    static let minDays = 2
    static let cooldownDays = 120
    /// Victorias que se recuerdan (de sobra para llegar a `minWins`).
    static let kept = 40

    /// Añade una victoria (`juego|aaaa-mm-dd`) sin repetir: reabrir un resultado ya visto no cuenta dos veces.
    static func adding(_ win: String, to log: [String]) -> [String] {
        log.contains(win) ? log : Array((log + [win]).suffix(kept))
    }

    /// Días distintos con alguna victoria.
    static func days(in log: [String]) -> Int {
        Set(log.compactMap { $0.split(separator: "|").last }).count
    }

    static func shouldAsk(log: [String], askedVersion: String?, version: String, lastAsk: Date?, now: Date) -> Bool {
        guard log.count >= minWins, days(in: log) >= minDays, askedVersion != version else { return false }
        if let lastAsk, now.timeIntervalSince(lastAsk) < Double(cooldownDays) * 86_400 { return false }
        return true
    }
}
// Fin de las reglas puras.

#if os(iOS)
import StoreKit
import UIKit

@MainActor enum ReviewPrompt {
    private static let logKey = "kuizzy.review.wins"
    private static let versionKey = "kuizzy.review.askedVersion"
    private static let dateKey = "kuizzy.review.lastAsk"

    /// Llamar cuando la hoja de resultado ya se ha cerrado. `navigating`: el jugador ha pedido otro juego.
    static func resultClosed(game: String, didWin: Bool, navigating: Bool, now: Date = Date()) {
        guard didWin else { return }
        let defaults = UserDefaults.standard
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        let log = ReviewRule.adding(game + "|" + fmt.string(from: now), to: defaults.stringArray(forKey: logKey) ?? [])
        defaults.set(log, forKey: logKey)

        #if DEBUG
        guard ProcessInfo.processInfo.environment["NR_REVIEW"] == "1" else { return }
        #endif
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard !navigating,
              ReviewRule.shouldAsk(log: log, askedVersion: defaults.string(forKey: versionKey), version: version,
                                   lastAsk: defaults.object(forKey: dateKey) as? Date, now: now) else { return }
        defaults.set(version, forKey: versionKey)
        defaults.set(now, forKey: dateKey)
        Task { @MainActor in
            // Un respiro tras el cierre de la hoja: el aviso no debe pisar la animación.
            try? await Task.sleep(for: .seconds(0.9))
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }) else { return }
            AppStore.requestReview(in: scene)
        }
    }
}
#endif
