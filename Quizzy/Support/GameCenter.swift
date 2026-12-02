#if os(iOS) || os(watchOS)
//
//  GameCenter.swift
//  Quizzy
//
//  Game Center (desde 2026-12-02): inicio de sesión callado al arrancar y envío de puntuaciones.
//  Si el jugador no tiene sesión, no pasa nada: el juego sigue igual y no se le molesta al abrir. La
//  pantalla para iniciar sesión solo sale si toca «Clasificaciones» en Ajustes (iPhone/iPad).
//  El reloj solo envía puntuaciones: watchOS no tiene pantalla de Game Center (se ven en el iPhone).
//  Con DEBUG, cada envío se escribe en la consola como `GCSUBMIT <id> <puntos>` (para comprobarlo en
//  simulador sin cuenta).
//

import Foundation
import GameKit
#if os(iOS)
import UIKit
#endif

@MainActor
enum GameCenter {
    private static var started = false
    #if os(iOS)
    /// Pantalla de inicio de sesión que Game Center nos dio y aún no se ha enseñado.
    private static var pendingLogin: UIViewController?
    #endif

    static var isAuthenticated: Bool { GKLocalPlayer.local.isAuthenticated }

    static func start() {
        guard !started else { return }
        started = true
        #if os(iOS)
        GKLocalPlayer.local.authenticateHandler = { controller, error in
            pendingLogin = controller
            log("auth \(GKLocalPlayer.local.isAuthenticated) \(error.map { "\($0)" } ?? "")")
        }
        #else
        GKLocalPlayer.local.authenticateHandler = { error in
            log("auth \(GKLocalPlayer.local.isAuthenticated) \(error.map { "\($0)" } ?? "")")
        }
        #endif
    }

    /// Envía `score` a la clasificación `board` (si hay sesión). Game Center guarda solo la mejor.
    static func submit(_ score: Int, board: String?) {
        guard let board, score > 0 else { return }
        log("GCSUBMIT \(board) \(score)")
        guard GKLocalPlayer.local.isAuthenticated else { return }
        Task {
            do {
                try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board])
            } catch {
                log("GCERROR \(board) \(error)")
            }
        }
    }

    #if os(iOS)
    /// Abre las clasificaciones; sin sesión, la pantalla de inicio de sesión de Game Center.
    /// `false` si no hay ninguna de las dos (Game Center desactivado en el dispositivo).
    @discardableResult
    static func showLeaderboards() -> Bool {
        if isAuthenticated {
            GKAccessPoint.shared.trigger(state: .leaderboards) {}
            return true
        }
        guard let login = pendingLogin, let top = topController() else { return false }
        pendingLogin = nil
        top.present(login, animated: true)
        return true
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
    #endif

    private static func log(_ text: String) {
        #if DEBUG
        print(text)
        #endif
    }
}
#endif
