#if os(iOS)
//
//  TiltMazeBoard.swift — Laberinto de bola (modo «Bola» de Laberinto, 2026-12-07). Motor: `TiltMazeModel.swift`.
//  Control: acelerómetro (Core Motion, gravedad) relativo a la postura al empezar («Recalibrar» la vuelve a tomar:
//  se puede jugar tumbado o con el iPad en la mesa) y, siempre, arrastrar el dedo sobre el tablero, que manda sobre
//  el sensor (simulador, accesibilidad o quien no quiera inclinar). Core Motion de gravedad no pide permiso.
//  OJO: el cierre del `Canvas` captura la fecha del fotograma (como en los arcades).
//

import SwiftUI
import CoreMotion

/// Sensor y dedo, fuera de SwiftUI (cambian en cada fotograma).
final class TiltInput {
    private let motion = CMMotionManager()
    private var reference: CGPoint?
    /// Core Motion ya entrega los ejes alineados con la vista del tablero (iOS 27+, `deviceMotionBody`).
    private var viewAligned = false
    var finger: CGPoint?
    var available: Bool { motion.isDeviceMotionAvailable }

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 60
        motion.startDeviceMotionUpdates()
    }
    func stop() { motion.stopDeviceMotionUpdates() }
    func recalibrate() { reference = nil }

    /// La vista del tablero como «cuerpo» de Core Motion (iOS 27+). Sin esto los ejes van fijos al aparato: en la
    /// pantalla interior del iPhone Duo (la otra cara) la bola rodaba al revés (Josu, 2026-12-12). Con esto el
    /// sistema entrega gravedad ya alineada con la vista, también al girar, en Split View y al abrir o cerrar el Duo,
    /// y sobra el mapeo a mano por orientación (que se queda solo para iOS 26).
    func attach(_ view: UIView?) {
        guard #available(iOS 27.0, *) else { return }
        let wasActive = motion.isDeviceMotionActive
        if wasActive { motion.stopDeviceMotionUpdates() }
        motion.deviceMotionBody = view
        viewAligned = view != nil
        reference = nil
        if wasActive { motion.startDeviceMotionUpdates() }
    }

    /// Inclinación en g, en ejes de pantalla (x derecha, y abajo).
    func tilt() -> CGPoint {
        if let f = finger { return f }
        guard let g = motion.deviceMotion?.gravity else { return .zero }
        let s = screen(g)
        if reference == nil { reference = s }
        return CGPoint(x: s.x - reference!.x, y: s.y - reference!.y)
    }

    /// Postura en grados, en ejes de pantalla: `roll`, lado derecho hacia abajo; `pitch`, 0 tumbado boca arriba y 90 de pie.
    /// En ángulo, y no en g, para que inclinar hacia delante responda igual con el iPhone casi vertical.
    func angles() -> (roll: CGFloat, pitch: CGFloat)? {
        guard let g = motion.deviceMotion?.gravity else { return nil }
        let s = screen(g)
        return (asin(min(1, max(-1, s.x))) * 180 / .pi, atan2(s.y, -g.z) * 180 / .pi)
    }

    private func screen(_ g: CMAcceleration) -> CGPoint {
        // Con `deviceMotionBody` la gravedad llega en los ejes de la vista (x derecha, y arriba).
        if viewAligned { return CGPoint(x: g.x, y: -g.y) }
        let o = (UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)?
            .effectiveGeometry.interfaceOrientation ?? .portrait
        switch o {
        case .landscapeLeft: return CGPoint(x: g.y, y: g.x)
        case .landscapeRight: return CGPoint(x: -g.y, y: -g.x)
        case .portraitUpsideDown: return CGPoint(x: -g.x, y: g.y)
        default: return CGPoint(x: g.x, y: -g.y)
        }
    }
}

/// Vista vacía bajo el tablero: solo le dice a Core Motion dónde está la interfaz (`TiltInput.attach`).
struct TiltBodyAnchor: UIViewRepresentable {
    let input: TiltInput

    final class Anchor: UIView {
        var onWindow: ((UIView?) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            onWindow?(window == nil ? nil : self)
        }
    }

    func makeUIView(context: Context) -> Anchor {
        let view = Anchor()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.onWindow = { [input] in input.attach($0) }
        return view
    }
    func updateUIView(_ view: Anchor, context: Context) {}
}

/// Estado mutable de la partida (no `@State` de valor: la física cambia 60 veces por segundo).
final class TiltSession {
    var ball: TiltBall
    var last: Date?
    var bumpAt: CGFloat = -1
    var hintUntil: CGFloat = -1
    var hintRoute: [GridCell] = []
    #if DEBUG
    var pilot: TiltPilot?
    #endif
    init(level: TiltMazeLevel) { ball = TiltBall(level: level) }
    /// Pista: la ruta desde donde está la bola, durante 5 s.
    func showHint(_ level: TiltMazeLevel) {
        hintRoute = level.route(from: ball.cell)
        hintUntil = ball.time + 5
    }
}

struct TiltMazeBoard: View {
    let level: TiltMazeLevel
    let active: Bool
    let session: TiltSession
    let input: TiltInput
    var onFell: () -> Void = {}
    var onWin: (_ falls: Int) -> Void

    @Environment(\.scenePhase) private var scene
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let cell = min(geo.size.width / CGFloat(level.cols), geo.size.height / CGFloat(level.rows))
            let size = CGSize(width: cell * CGFloat(level.cols), height: cell * CGFloat(level.rows))
            TimelineView(.animation(paused: !active || scene != .active)) { timeline in
                let frame = timeline.date
                Canvas { ctx, _ in
                    _ = frame
                    draw(&ctx, cell: cell)
                }
                .onChange(of: timeline.date) { _, now in tick(now) }
            }
            .frame(width: size.width, height: size.height)
            .background { TiltBodyAnchor(input: input).accessibilityHidden(true) }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    // Arrastrar = inclinar hacia donde va el dedo (80 pt ≈ media g).
                    let k: CGFloat = 0.5 / 80
                    input.finger = CGPoint(x: v.translation.width * k, y: v.translation.height * k)
                }
                .onEnded { _ in input.finger = nil })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: [PZColor.surface.mix(with: .white, by: 0.06), PZColor.surface.mix(with: .black, by: 0.10)],
                                     startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.40), radius: 10, y: 5)
        }
        .padding(.horizontal, 16)
        .onAppear { input.start(); session.last = nil }
        .onDisappear { input.stop() }
        .onChange(of: scene) { _, s in if s != .active { session.last = nil; input.finger = nil } }
        .accessibilityElement()
        .accessibilityLabel(AppLanguage.text("Tablero del laberinto de bola", "Ball maze board"))
        .accessibilityHint(AppLanguage.text("Inclina el dispositivo o arrastra sobre el tablero para mover la bola", "Tilt the device or drag on the board to roll the ball"))
    }

    // MARK: Bucle

    private func tick(_ now: Date) {
        guard active else { return }
        defer { session.last = now }
        guard let last = session.last else { return }
        let dt = CGFloat(min(1.0 / 30, max(0, now.timeIntervalSince(last))))
        var tilt = input.tilt()
        #if DEBUG
        if session.pilot != nil { tilt = session.pilot!.tilt(ball: session.ball, level: level) }
        #endif
        switch session.ball.step(dt: dt, tilt: tilt, level: level) {
        case .none: break
        case .bump(let v):
            if session.ball.time - session.bumpAt > 0.09 { session.bumpAt = session.ball.time; if v > 3 { UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: min(1, v / 6)) } else { PZHaptics.tick() } }
        case .fell: PZHaptics.warning(); onFell()
        case .checkpoint: PZHaptics.success()
        case .won: onWin(session.ball.falls)
        }
    }

    // MARK: Dibujo

    private func draw(_ ctx: inout GraphicsContext, cell: CGFloat) {
        func p(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x * cell, y: q.y * cell) }
        let ball = session.ball

        // Agujeros: pozo oscuro con borde.
        for h in level.holes {
            let c = p(h.center), r = h.radius * cell
            let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
            ctx.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [.black, .black.opacity(0.75)]),
                                                                center: CGPoint(x: c.x, y: c.y + r * 0.2), startRadius: 0, endRadius: r))
            ctx.stroke(Path(ellipseIn: rect), with: .linearGradient(Gradient(colors: [.black.opacity(0.5), .white.opacity(0.22)]),
                                                                  startPoint: CGPoint(x: c.x, y: rect.minY), endPoint: CGPoint(x: c.x, y: rect.maxY)),
                       lineWidth: max(1, cell * 0.03))
        }
        // Meta: agujero dorado con halo y estrella.
        let g = p(level.goalCenter), gr = TiltMazeLevel.goalRadius * cell
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: Color(hex: 0xF2C14E).opacity(0.8), radius: cell * 0.22))
            layer.fill(Path(ellipseIn: CGRect(x: g.x - gr, y: g.y - gr, width: 2 * gr, height: 2 * gr)),
                       with: .radialGradient(Gradient(colors: [Color(hex: 0x6B4A00), Color(hex: 0xF2C14E)]), center: g, startRadius: 0, endRadius: gr))
        }
        ctx.draw(Text("★").font(.system(size: cell * 0.3, weight: .bold)).foregroundStyle(.white.opacity(0.9)), at: g)
        // Banderas: anillo; rellenas al pasarlas.
        for k in level.checkpoints {
            let c = p(TiltMazeLevel.center(level.route[k])), r = cell * 0.17
            let passed = ball.checkpoint >= k
            let ring = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            if passed { ctx.fill(ring, with: .color(PZColor.success.opacity(0.85))) }
            ctx.stroke(ring, with: .color(PZColor.success), lineWidth: max(1.5, cell * 0.05))
            var flag = ctx.resolve(Image(systemName: "flag.fill"))
            flag.shading = .color(passed ? .white : PZColor.success)
            let f = cell * 0.16
            ctx.draw(flag, in: CGRect(x: c.x - f / 2, y: c.y - f / 2, width: f, height: f))
        }
        // Pista: ruta punteada.
        if ball.time < session.hintUntil, session.hintRoute.count > 1 {
            var path = Path()
            path.move(to: p(ball.pos))
            for c in session.hintRoute.dropFirst() { path.addLine(to: p(TiltMazeLevel.center(c))) }
            let fade = min(1, (session.hintUntil - ball.time) / 0.8)
            ctx.stroke(path, with: .color(PZ.maze.opacity(0.85 * fade)),
                       style: StrokeStyle(lineWidth: cell * 0.09, lineCap: .round, lineJoin: .round, dash: [cell * 0.05, cell * 0.2]))
        }
        // Paredes en relieve: sombra hacia abajo y cara clara.
        var walls = Path()
        for list in level.wallRects { for w in list { walls.addRoundedRect(in: CGRect(x: w.minX * cell, y: w.minY * cell, width: w.width * cell, height: w.height * cell),
                                                                        cornerSize: CGSize(width: cell * 0.05, height: cell * 0.05)) } }
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.45), radius: cell * 0.05, x: 0, y: cell * 0.06))
            layer.fill(walls, with: .color(scheme == .dark ? Color(hex: 0xC9C3E8) : Color(hex: 0x4A3F7A)))
        }

        // Bola: metálica, con sombra; al caer se encoge y se oscurece.
        var scale: CGFloat = 1, dark: CGFloat = 0
        if case .falling(let t, _) = ball.state { let k = min(1, t / TiltBall.fallTime); scale = 1 - 0.75 * k; dark = k }
        let r = TiltMazeLevel.ballRadius * cell * scale, c = p(ball.pos)
        let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        if scale > 0.99 {
            ctx.fill(Path(ellipseIn: rect.offsetBy(dx: r * 0.18, dy: r * 0.3)), with: .color(.black.opacity(0.35)))
        }
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
            Gradient(colors: [Color.white.mix(with: .black, by: dark * 0.8), Color(hex: 0xB8BCC8).mix(with: .black, by: dark * 0.8),
                              Color(hex: 0x55596A).mix(with: .black, by: dark * 0.8)]),
            center: CGPoint(x: c.x - r * 0.35, y: c.y - r * 0.4), startRadius: 0, endRadius: r * 1.6))
    }
}
#endif
