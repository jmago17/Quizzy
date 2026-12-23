#if os(iOS)
//
//  ArcadeStick.swift — Kuizzy (iPhone / iPad)
//  Joystick en pantalla, opcional, para los tres arcades (desde 2026-12-22). Se elige en la pantalla
//  de inicio o en la pausa de cualquiera de ellos y vale para todos; por defecto se sigue jugando con el dedo.
//  Es FLOTANTE: en reposo se ve abajo, y al apoyar el pulgar en cualquier sitio la base va ahí (así
//  sirve igual para zurdos y para el Duo abierto). Si el pulgar se sale, la base lo sigue.
//  Fija VELOCIDAD, no posición. Lo dibuja el `Canvas` de cada juego: no reconstruye vistas.
//  Rehecho el 2026-12-23 (Josu: «es muy difícil de usar»): a fondo con 32 pt de pulgar en vez de 50, respuesta
//  casi proporcional, `horizontal` para los juegos de un solo eje (que el pulgar suba o baje ya no frena) y, si
//  se toca un lado del dibujo, empuja hacia ese lado desde el primer momento. Pruebas: `Tests/Stick`.
//  Dos ejes (Escuadrón, Josu: «se me va para arriba»): el pulgar barre inclinado, y como el avión descansa en el
//  borde de abajo, lo que se cuela hacia abajo se pierde y lo de arriba se acumula. Por eso arriba/abajo hay que
//  pedirlo a propósito: ver `anchor`, `move` y `vector`.
//

import SwiftUI

final class ArcadeStick {
    /// Radio del dibujo y recorrido del pulgar hasta ir a fondo.
    static let radius: CGFloat = 50
    static let travel: CGFloat = 32
    static let deadZone: CGFloat = 0.12
    /// Grados sobre la horizontal: hasta `flat` es un barrido de lado puro; desde `free`, la dirección tal cual.
    static let flat: CGFloat = 28, free: CGFloat = 48

    /// Marcianitos y Goteras: solo izquierda y derecha.
    let horizontal: Bool
    private(set) var base: CGPoint?
    private var knob: CGPoint = .zero

    init(horizontal: Bool = false) { self.horizontal = horizontal }

    func move(from start: CGPoint, to p: CGPoint, rest: CGPoint) {
        var b = base ?? anchor(start, rest: rest)
        if horizontal {
            b.y = p.y
        } else if base != nil {
            // Al barrer de lado, la altura del centro se va poniendo a la del pulgar: la inclinación no se acumula.
            // Solo si el pulgar va casi plano: una diagonal a propósito (45°) no se toca.
            let mx = abs(p.x - knob.x), my = abs(p.y - knob.y)
            let level = min(1, max(0, (0.9 - my / max(mx, 0.01)) / 0.35))
            b.y += (knob.y - b.y) * min(1, mx / Self.travel) * level
        }
        let dx = p.x - b.x, dy = p.y - b.y, d = hypot(dx, dy)
        if d > Self.travel {
            b.x += dx * (1 - Self.travel / d)
            b.y += dy * (1 - Self.travel / d)
        }
        base = b
        knob = p
    }

    /// En un lado del joystick dibujado, el centro es el del dibujo y ya empuja hacia ese lado; si no, donde cae el
    /// pulgar. La altura es siempre la del pulgar: apoyarlo un poco alto no debe lanzar el avión hacia delante.
    private func anchor(_ p: CGPoint, rest: CGPoint) -> CGPoint {
        let d = hypot(p.x - rest.x, p.y - rest.y)
        return abs(p.x - rest.x) > 18 && d < Self.radius + 12 ? CGPoint(x: rest.x, y: p.y) : p
    }

    func release() { base = nil }

    /// −1…1 en cada eje; 0 dentro de la zona muerta.
    var vector: CGVector {
        guard let base else { return .zero }
        let dx = (knob.x - base.x) / Self.travel, dy = (knob.y - base.y) / Self.travel
        let d = min(1, hypot(dx, dy))
        guard d > Self.deadZone else { return .zero }
        let speed = pow((d - Self.deadZone) / (1 - Self.deadZone), 1.15)
        if horizontal { return CGVector(dx: dx < 0 ? -speed : speed, dy: 0) }
        var angle = atan2(abs(dy), abs(dx)) * 180 / .pi
        if angle < Self.flat { angle = 0 } else if angle < Self.free { angle = (angle - Self.flat) / (Self.free - Self.flat) * Self.free }
        // Zona muerta propia, más ancha, para arriba y abajo: nada hasta 8 pt, entera desde 18.
        let lift = min(1, max(0, (abs(dy) - 0.25) / 0.3))
        let vx = speed * cos(angle * .pi / 180), vy = speed * sin(angle * .pi / 180) * lift
        return CGVector(dx: dx < 0 ? -vx : vx, dy: dy < 0 ? -vy : vy)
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
        // Un solo eje: carril tumbado con flechas, para que se vea que solo va a los lados.
        let half = horizontal ? CGSize(width: r + 16, height: 32) : CGSize(width: r, height: r)
        let ring = Path(roundedRect: CGRect(x: center.x - half.width, y: center.y - half.height, width: half.width * 2, height: half.height * 2),
                        cornerRadius: half.height)
        ctx.fill(ring, with: .color(.black.opacity(0.22)))
        ctx.fill(ring, with: .color(.white.opacity(on ? 0.12 : 0.07)))
        ctx.stroke(ring, with: .color(.white.opacity(on ? 0.5 : 0.28)), lineWidth: 1.5)
        if horizontal {
            for side in [CGFloat(-1), 1] {
                ctx.draw(Text(Image(systemName: side < 0 ? "chevron.left" : "chevron.right")).font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.white.opacity(vector.dx * side > 0 ? 0.95 : 0.4)), at: CGPoint(x: center.x + side * (half.width - 11), y: center.y))
            }
        }
        let k = on ? knob : center, kr: CGFloat = 23
        let top = Path(ellipseIn: CGRect(x: k.x - kr, y: k.y - kr, width: kr * 2, height: kr * 2))
        ctx.fill(top, with: .linearGradient(Gradient(colors: [.white.opacity(on ? 0.9 : 0.5), .white.opacity(on ? 0.6 : 0.28)]),
                                            startPoint: CGPoint(x: k.x, y: k.y - kr), endPoint: CGPoint(x: k.x, y: k.y + kr)))
    }
}

/// «Dedo | Joystick | Inclinar», en la pantalla de inicio y en la pausa de los arcades.
struct ArcadeControlPicker: View {
    let color: Color
    @AppStorage(ArcadeControl.key) private var mode = ArcadeControl.initial

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ArcadeControl.offered, id: \.self) { segment($0) }
        }
        .padding(3)
        .background(PZColor.surface.opacity(0.92), in: Capsule())
        .fixedSize()
    }

    private func segment(_ value: ArcadeControl) -> some View {
        Button {
            mode = value
            PZHaptics.tick()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: value.icon).font(.system(size: 13, weight: .bold))
                Text(value.title)
            }
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(mode == value ? .black : PZColor.ink)
                .padding(.horizontal, 11)
                .frame(minHeight: 44)
                .background(mode == value ? color : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value.title)
        .accessibilityAddTraits(mode == value ? .isSelected : [])
    }
}
#endif
