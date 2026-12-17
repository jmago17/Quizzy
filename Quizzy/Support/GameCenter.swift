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
import Network
#if os(iOS)
import UIKit
#endif

/// Game Center keeps one best score per player, leaderboard and occurrence.
/// Retain failed entries even after expiry, but never replay them in a later occurrence.
@MainActor
final class ScoreQueue {
    struct Entry: Codable, Equatable {
        let player: String
        let board: String
        let period: Int?
        let score: Int
        var confirmed = false

        static func period(at date: Date) -> Int {
            // GameCenterBoards: recurring boards reset at 06:00 UTC.
            Int(floor((date.timeIntervalSince1970 - 6 * 3600) / 86400))
        }

        func current(at date: Date) -> Bool {
            period == nil || period == Self.period(at: date)
        }
    }

    private let defaults: UserDefaults
    private let key = "kuizzy.gameCenter.scores.v1"
    private var entries: [Entry]
    private var sending = false
    private var requested = false

    init(defaults: UserDefaults) {
        self.defaults = defaults
        entries = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: key) }
    }

    func enqueue(_ score: Int, board: String, player: String, now: Date) {
        let daily = board.hasPrefix(GameCenterBoards.prefix + "daily.")
        let period = daily ? Entry.period(at: now) : nil
        let entry = Entry(player: player, board: board, period: period, score: score)
        entries.removeAll { $0.confirmed && !$0.current(at: now) }
        if let i = entries.firstIndex(where: { $0.player == player && $0.board == board && $0.period == period }) {
            let lowerWins = daily && board != GameCenterBoards.daily(.arrows, language: .spanish)
            guard lowerWins ? score < entries[i].score : score > entries[i].score else { return }
            entries[i] = entry
        } else {
            entries.append(entry)
        }
        persist()
    }

    func flush(player: () -> String?, now: () -> Date,
               send: (Entry) async throws -> Void) async {
        if sending { requested = true; return }
        sending = true
        defer { sending = false }
        repeat {
            requested = false
            for entry in entries where !entry.confirmed {
                guard entry.player == player(), entry.current(at: now()), entries.contains(entry) else { continue }
                do {
                    try await send(entry)
                    // A better score may have arrived while awaiting GameKit.
                    if let i = entries.firstIndex(of: entry) {
                        entries[i].confirmed = true
                        persist()
                    }
                } catch {
                    #if DEBUG
                    print("GCERROR \(entry.board) \(error)")
                    #endif
                }
            }
        } while requested
    }
}

@MainActor
enum GameCenter {
    private static var started = false
    private static let scores = ScoreQueue(defaults: .standard)
    private static let monitor = NWPathMonitor()

    private static var playerID: String? {
        guard isAuthenticated else { return nil }
        #if os(watchOS)
        // gamePlayerID is unavailable on watchOS.
        let id = GKLocalPlayer.local.playerID
        #else
        let id = GKLocalPlayer.local.gamePlayerID
        #endif
        return id.isEmpty || id == "Unknown Player" ? nil : id
    }
    #if os(iOS)
    /// Pantalla de inicio de sesión que Game Center nos dio y aún no se ha enseñado.
    private static var pendingLogin: UIViewController?
    #endif

    static var isAuthenticated: Bool { GKLocalPlayer.local.isAuthenticated }

    static func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { path in
            if path.status == .satisfied { Task { @MainActor in retry() } }
        }
        monitor.start(queue: DispatchQueue(label: "kuizzy.gameCenter.path"))
        #if os(iOS)
        GKLocalPlayer.local.authenticateHandler = { controller, error in
            pendingLogin = controller
            retry()
            log("auth \(GKLocalPlayer.local.isAuthenticated) \(error.map { "\($0)" } ?? "")")
        }
        #else
        GKLocalPlayer.local.authenticateHandler = { error in
            retry()
            log("auth \(GKLocalPlayer.local.isAuthenticated) \(error.map { "\($0)" } ?? "")")
        }
        #endif
    }

    /// Envía `score` a la clasificación `board` (si hay sesión). Game Center guarda solo la mejor.
    static func submit(_ score: Int, board: String?) {
        guard let board, score > 0 else { return }
        log("GCSUBMIT \(board) \(score)")
        // A guest score cannot safely be assigned to whoever signs in next.
        guard let playerID else { return }
        scores.enqueue(score, board: board, player: playerID, now: .now)
        retry()
    }

    static func retry() {
        guard isAuthenticated else { return }
        Task {
            await scores.flush(player: { playerID }, now: { .now }) { entry in
                if let period = entry.period {
                    let boards = try await GKLeaderboard.loadLeaderboards(IDs: [entry.board])
                    guard let board = boards.first, let start = board.startDate,
                          ScoreQueue.Entry.period(at: start) == period,
                          start <= Date(), Date() < start.addingTimeInterval(board.duration),
                          entry.current(at: .now), playerID == entry.player else { throw CancellationError() }
                    try await board.submitScore(entry.score, context: 0, player: GKLocalPlayer.local)
                } else {
                    try await GKLeaderboard.submitScore(entry.score, context: 0, player: GKLocalPlayer.local,
                                                        leaderboardIDs: [entry.board])
                }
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
