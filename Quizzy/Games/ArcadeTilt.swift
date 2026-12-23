#if os(iOS)
//
//  ArcadeTilt.swift — Kuizzy (iPhone / iPad)
//  «Inclinar»: Escuadrón, Marcianitos y Goteras con el acelerómetro (Josu, 2026-12-23). El sensor es `TiltInput`, el
//  del Laberinto de bola (ejes de la vista en iOS 27+: también en la interior del Duo y al girar).
//  La inclinación marca la POSICIÓN, no la velocidad: al enderezar se vuelve al centro y nada se acumula.
//  El centro es la postura al empezar o al seguir tras la pausa. Pruebas: `Tests/Slide`.
//

import SwiftUI

/// Con qué se manejan los arcades. Vale para los tres.
enum ArcadeControl: String {
    case finger
    /// El valor guardado es el del antiguo joystick: quien lo usaba pasa a «Deslizar».
    case slide = "stick"
    case tilt

    static let key = "arcade.control"
    /// Hasta el build 202 era un sí/no («arcade.stick»).
    static var initial: ArcadeControl { UserDefaults.standard.bool(forKey: "arcade.stick") ? .slide : .finger }

    var icon: String {
        switch self {
        case .finger: "hand.draw.fill"
        case .slide: "arrow.left.and.right"
        case .tilt: "iphone.gen3.radiowaves.left.and.right"
        }
    }
    var title: String {
        switch self {
        case .finger: AppLanguage.text("Dedo", "Finger")
        case .slide: AppLanguage.text("Deslizar", "Slide")
        case .tilt: AppLanguage.text("Inclinar", "Tilt")
        }
    }
    static var slideHint: String { AppLanguage.text("Desliza el pulgar donde quieras", "Slide your thumb anywhere") }
    static var tiltHint: String { AppLanguage.text("El centro es tu postura al empezar", "Center is how you hold it at the start") }
    static var offered: [ArcadeControl] { ArcadeTilt.available ? [.finger, .slide, .tilt] : [.finger, .slide] }
}

/// De grados a sitio en el campo (0…1 en cada eje). Sin sensor ni reloj: lo prueba `Tests/Slide`.
struct TiltAim {
    /// Grados hasta el borde: a los lados y de punta a punta en vertical.
    static let side: CGFloat = 18, depth: CGFloat = 24
    /// Altura con la postura de reposo: 18° hacia delante hasta arriba, 6° hacia atrás hasta abajo.
    static let restY: CGFloat = 0.75
    /// Campos por segundo como mucho: al recalibrar no se teletransporta.
    static let reach: CGFloat = 3.5

    /// `roll`: grados a la derecha; `pitch`: grados hacia ti (negativo, hacia delante).
    static func target(roll: CGFloat, pitch: CGFloat) -> CGPoint {
        CGPoint(x: min(1, max(0, 0.5 + roll / (2 * side))), y: min(1, max(0, restY + pitch / depth)))
    }

    /// Un fotograma hacia el sitio pedido: 50 ms de suavizado, que quita el temblor de la mano.
    static func ease(_ value: CGFloat, to want: CGFloat, dt: CGFloat) -> CGFloat {
        let step = (want - value) * (1 - exp(-dt / 0.05))
        return value + max(-reach * dt, min(reach * dt, step))
    }

    /// Diferencia de ángulos en −180…180.
    static func delta(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        let d = (a - b).truncatingRemainder(dividingBy: 360)
        return d > 180 ? d - 360 : d < -180 ? d + 360 : d
    }
}

/// El sensor de un arcade.
final class ArcadeTilt {
    #if DEBUG
    /// QW_TILT="grados derecha,grados hacia ti": inclinación simulada, 0,4 s después de empezar (el simulador no tiene sensor).
    private static let fake: [CGFloat]? = ProcessInfo.processInfo.environment["QW_TILT"].map { $0.split(separator: ",").compactMap { Double($0).map { CGFloat($0) } } }
    #endif
    static let available: Bool = {
        #if DEBUG
        if fake?.count == 2 { return true }
        #endif
        return TiltInput().available
    }()

    let input = TiltInput()
    private var center: (roll: CGFloat, pitch: CGFloat)?
    private var began = Date()

    func recalibrate() { center = nil; began = Date() }

    func step(x: inout CGFloat, y: inout CGFloat, dt: CGFloat) {
        guard let now = angles() else { return }
        guard let center else { self.center = now; return }
        let want = TiltAim.target(roll: TiltAim.delta(now.roll, center.roll), pitch: TiltAim.delta(now.pitch, center.pitch))
        x = TiltAim.ease(x, to: want.x, dt: dt)
        y = TiltAim.ease(y, to: want.y, dt: dt)
    }

    private func angles() -> (roll: CGFloat, pitch: CGFloat)? {
        #if DEBUG
        if let f = Self.fake, f.count == 2 { return Date().timeIntervalSince(began) < 0.4 ? (0, 45) : (f[0], 45 + f[1]) }
        #endif
        return input.angles()
    }
}

extension View {
    /// Enciende el sensor mientras se use «Inclinar» y no deja que se apague la pantalla durante la partida (no se toca).
    func arcadeTilt(_ tilt: ArcadeTilt, on: Bool, playing: Bool) -> some View {
        background(TiltBodyAnchor(input: tilt.input))
            .onChange(of: on, initial: true) { _, on in
                if on { tilt.input.start() } else { tilt.input.stop() }
            }
            .onChange(of: on && playing) { _, awake in UIApplication.shared.isIdleTimerDisabled = awake }
            .onDisappear {
                tilt.input.stop()
                UIApplication.shared.isIdleTimerDisabled = false
            }
    }
}
#endif
