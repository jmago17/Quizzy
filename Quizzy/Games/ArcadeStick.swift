#if os(iOS)
//
//  ArcadeStick.swift — Kuizzy (iPhone / iPad)
//  Joystick en pantalla, opcional, para los tres arcades (desde 2026-12-22). Se elige en la pantalla
//  de inicio o en la pausa de cualquiera de ellos y vale para todos; por defecto se sigue jugando con el dedo.
//  Es FLOTANTE: en reposo se ve abajo, y al apoyar el pulgar en cualquier sitio la base va ahí (así
//  sirve igual para zurdos y para el Duo abierto). Si el pulgar se sale, la base lo sigue.
//  Fija VELOCIDAD, no posición. Lo dibuja el `Canvas` de cada juego: no reconstruye vistas.
//

import SwiftUI

final class ArcadeStick {
    static let key = "arcade.stick"
    static let radius: CGFloat = 50
    static let deadZone: CGFloat = 0.14

    private(set) var base: CGPoint?
    private var knob: CGPoint = .zero

    func move(from start: CGPoint, to p: CGPoint) {
        var b = base ?? start
        let dx = p.x - b.x, dy = p.y - b.y, d = hypot(dx, dy)
        if d > Self.radius {
            b.x += dx * (1 - Self.radius / d)
            b.y += dy * (1 - Self.radius / d)
        }
        base = b
        knob = p
    }

    func release() { base = nil }

    /// −1…1 en cada eje; 0 dentro de la zona muerta. Algo suave al principio para poder afinar.
    var vector: CGVector {
        guard let base else { return .zero }
        let dx = (knob.x - base.x) / Self.radius, dy = (knob.y - base.y) / Self.radius
        let d = min(1, hypot(dx, dy))
        guard d > Self.deadZone else { return .zero }
        let k = pow((d - Self.deadZone) / (1 - Self.deadZone), 1.3) / d
        return CGVector(dx: dx * k, dy: dy * k)
    }

    /// En vertical, abajo al centro; en ventanas anchas, en la esquina, donde cae el pulgar.
    static func rest(in size: CGSize, safe: EdgeInsets) -> CGPoint {
        CGPoint(x: isWide(size) ? safe.leading + radius + 34 : size.width / 2,
                y: size.height - safe.bottom - radius - 14)
    }

    static func isWide(_ size: CGSize) -> Bool { size.width > size.height }

    /// Franja de abajo (puntos de pantalla, sin la zona segura) que el juego deja libre para el joystick.
    static func reserve(in size: CGSize) -> CGFloat { isWide(size) ? 0 : radius * 2 + 28 }

    func draw(in ctx: inout GraphicsContext, size: CGSize, safe: EdgeInsets) {
        let center = base ?? Self.rest(in: size, safe: safe), r = Self.radius
        let on = base != nil
        let ring = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        ctx.fill(ring, with: .color(.black.opacity(0.22)))
        ctx.fill(ring, with: .color(.white.opacity(on ? 0.12 : 0.07)))
        ctx.stroke(ring, with: .color(.white.opacity(on ? 0.5 : 0.28)), lineWidth: 1.5)
        let k = on ? knob : center, kr: CGFloat = 23
        let top = Path(ellipseIn: CGRect(x: k.x - kr, y: k.y - kr, width: kr * 2, height: kr * 2))
        ctx.fill(top, with: .linearGradient(Gradient(colors: [.white.opacity(on ? 0.9 : 0.5), .white.opacity(on ? 0.6 : 0.28)]),
                                            startPoint: CGPoint(x: k.x, y: k.y - kr), endPoint: CGPoint(x: k.x, y: k.y + kr)))
    }
}

/// «Dedo | Joystick», en la pantalla de inicio y en la pausa de los arcades.
struct ArcadeControlPicker: View {
    let color: Color
    @AppStorage(ArcadeStick.key) private var stick = false

    var body: some View {
        HStack(spacing: 0) {
            segment(AppLanguage.text("Dedo", "Finger"), icon: "hand.draw.fill", value: false)
            segment("Joystick", icon: "gamecontroller.fill", value: true)
        }
        .padding(3)
        .background(PZColor.surface.opacity(0.92), in: Capsule())
        .fixedSize()
    }

    private func segment(_ title: String, icon: String, value: Bool) -> some View {
        Button {
            stick = value
            PZHaptics.tick()
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(stick == value ? .black : PZColor.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(stick == value ? color : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(stick == value ? .isSelected : [])
    }
}
#endif
