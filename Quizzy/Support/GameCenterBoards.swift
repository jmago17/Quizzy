#if os(iOS) || os(watchOS)
//
//  GameCenterBoards.swift
//  Quizzy
//
//  Identificadores de las clasificaciones de Game Center (desde 2026-12-02, versión 1.1).
//  Puros (sin GameKit) para poder probarlos en `Tests/GameCenter`. Se crean igual en App Store Connect.
//
//  - Diarias (se reinician cada día a las 23:00 UTC desde el 2026-12-21: medianoche en Madrid en invierno, la 1:00
//    en verano; antes 06:00 UTC. Los juegos cambian a la medianoche LOCAL, así que en América una partida de la
//    tarde-noche cae ya en la tabla del día siguiente; decidido por Josu, priorizando España):
//    tiempo del diario del iPhone/iPad, de menor a mayor. Por idioma cuando la partida cambia con él
//    (la palabra de Palabro no es la misma en español que en inglés); Laberinto es igual en los dos.
//    Flechazo: niveles superados en la partida del día, de mayor a menor. Flotilla (2026-12-20): disparos
//    para hundir la flota del día, de menor a mayor (solo si se gana). Hashtag salió del catálogo ese día:
//    su tabla queda en `timedDaily` porque existe en App Store Connect, pero ya no recibe puntos.
//    Sudoku, Elemental y Sabueso (2026-12-20): tiempo, sin idioma (los juegos
//    ya son siempre en español). En los dos misterios un fallo al resolver suma 1 minuto, para que probar
//    combinaciones a ciegas no gane la tabla. Fuera: el reloj (sus tableros son otros).
//  - Arcades: récord de siempre, de mayor a menor. Los del reloj por su id; los del iPhone aparte (Escuadrón;
//    Goteras y Marcianitos desde 2026-12-13).
//

import Foundation

enum GameCenterBoards {
    static let prefix = "kuizzy."

    /// Diarios con clasificación por tiempo.
    static let timedDaily: [PuzzleKind] = [.quartiles, .wordsearch, .crossword, .minicross, .maze, .wordle, .anygram, .hashtag, .decoder]

    /// Arcades del reloj (ids de `WatchArcade`/`ArcadeInfo`) y el Escuadrón del iPhone.
    static let watchArcades = ["jump", "aliens", "planes", "bubbles", "leaks", "ink", "safe", "drift", "turret"]
    static let phoneSquadron = "squadron.phone"
    static let phoneLeaks = "leaks.phone"
    static let phoneAliens = "aliens.phone"

    /// Clasificación diaria del juego, o `nil` si no tiene.
    static func daily(_ kind: PuzzleKind, language: PuzzleLanguage) -> String? {
        switch kind {
        case .arrows: return prefix + "daily.arrows"
        case .fleet: return prefix + "daily.fleet"
        case .sudoku, .murdle, .murdoku: return prefix + "daily.\(kind.rawValue)"   // 2026-12-20, sin idioma
        case .maze: return prefix + "daily.maze"
        case .quartiles where language == .english: return nil       // Trocitos no existe en inglés
        default:
            guard timedDaily.contains(kind) else { return nil }
            return prefix + "daily.\(kind.rawValue).\(language == .english ? "en" : "es")"
        }
    }

    static func arcade(_ id: String) -> String { prefix + "arcade.\(id)" }

    /// Todas, para comprobar que coinciden con App Store Connect.
    static var all: [String] {
        var ids: [String] = []
        for language in [PuzzleLanguage.spanish, .english] {
            for kind in timedDaily + [.arrows, .fleet, .sudoku, .murdle, .murdoku] {
                if let id = daily(kind, language: language), !ids.contains(id) { ids.append(id) }
            }
        }
        return ids + (watchArcades + [phoneSquadron, phoneLeaks, phoneAliens]).map(arcade)
    }
}
#endif
