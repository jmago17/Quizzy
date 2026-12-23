#if os(iOS)
//
//  ArcadeSlide.swift — Kuizzy (iPhone / iPad)
//  «Deslizar»: Escuadrón, Marcianitos y Goteras con el pulgar en cualquier sitio de la pantalla. La nave copia el MOVIMIENTO
//  del pulgar (como un trackpad): si se para, la nave se para en ese mismo fotograma.
//  Sustituye al joystick (2026-12-22/23), que marcaba velocidad: para frenar había que devolver el pulgar al centro y la nave
//  se pasaba (Josu: «espero que pare, pero la nave sigue yendo»). Pruebas: `Tests/Slide`.
//

import SwiftUI

final class ArcadeSlide {
    /// Puntos de pantalla por segundo como mucho; lo que sobra se tira, para que la nave nunca siga sola después.
    static let limit: CGFloat = 2600

    private(set) var thumb: CGPoint?
    private var pending = CGVector.zero

    func move(to p: CGPoint) {
        if let last = thumb {
            pending.dx += p.x - last.x
            pending.dy += p.y - last.y
        }
        thumb = p
    }

    func release() { thumb = nil; pending = .zero }

    /// Lo que se mueve la nave en este fotograma, en puntos de pantalla.
    func take(width: CGFloat, dt: CGFloat) -> CGVector {
        defer { pending = .zero }
        let k = Self.gain(width: width), top = Self.limit * dt
        // En vertical, algo menos: el pulgar barre inclinado y el avión no debe irse hacia delante.
        return CGVector(dx: min(top, max(-top, pending.dx * k)), dy: min(top, max(-top, pending.dy * k * 0.75)))
    }

    /// De lado a lado con unos 250 pt de pulgar, sin volverse nerviosa en ventanas anchas.
    static func gain(width: CGFloat) -> CGFloat { min(2.4, max(1.6, width / 250)) }

    /// Un halo tenue bajo el pulgar: no tapa el juego ni reserva sitio.
    func draw(in ctx: inout GraphicsContext) {
        guard let p = thumb else { return }
        let ring = Path(ellipseIn: CGRect(x: p.x - 34, y: p.y - 34, width: 68, height: 68))
        ctx.fill(ring, with: .color(.white.opacity(0.08)))
        ctx.stroke(ring, with: .color(.white.opacity(0.3)), lineWidth: 1.5)
    }
}

/// «Dedo | Deslizar | Inclinar», en la pantalla de inicio y en la pausa de los arcades.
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
