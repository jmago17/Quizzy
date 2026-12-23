#if os(iOS)
//
//  AliensGame.swift — Kuizzy (iPhone / iPad)
//  Marcianitos en el iPhone (desde 2026-12-06). El juego es `AlienWorld`, el MISMO motor del reloj
//  (`QuizzyWatch/WatchAliensView.swift`, compartido por `project.yml`), con las opciones del iPhone:
//  formaciones de 10×5, entrada en vuelo, tiradores, picados en escuadrilla y nodriza cada 5 oleadas.
//  Aquí solo va lo propio del iPhone:
//   · Campo lógico de 260 pt de ancho escalado a la pantalla (≈1,5×); en apaisado/iPad se limita a 340 y
//     queda centrado, con el espacio de fondo hasta los bordes.
//   · Control: el dedo marca la posición horizontal (en cualquier parte de la pantalla) y la nave va hacia
//     ella deprisa sin teletransportarse. La nave va alta, con una franja libre debajo para el dedo.
//   · Disparo automático. Marcador, vidas y mejoras pintados aquí.
//  Misma estructura que `SquadronGame.swift` (botones de cristal, pausa automática al salir de la app).
//  OJO: el cierre del `Canvas` captura la fecha del fotograma (ver nota de `WatchArcade.swift`).
//

import SwiftUI

enum PhoneAliens {
    static let bestKey = "arcade.aliens.best"
    static var title: String { WatchAliens.info.title }
    static var color: Color { WatchAliens.info.color }
    static var blurb: String { AppLanguage.text("Desliza el dedo para mover la nave", "Slide your finger to move the ship") }
}

private struct AliensField: Equatable {
    var full: CGSize = .zero
    var scale: CGFloat = 1
    var logical: CGSize = .zero
    var originX: CGFloat = 0
    var safe = EdgeInsets()

    init() {}
    init(full: CGSize, safe: EdgeInsets) {
        self.full = full
        self.safe = safe
        guard full.width > 0, full.height > 0 else { return }
        scale = min(full.width / 260, full.height / 400)
        let w = min(340, full.width / scale)
        logical = CGSize(width: w, height: full.height / scale)
        originX = (full.width - w * scale) / 2
    }
    var hudY: CGFloat { safe.top + 24 }
}

/// Dedo, fuera de SwiftUI: cambia en cada evento y no debe reconstruir la vista.
private final class AliensControl {
    var x: CGFloat = 0.5
    var finger: CGFloat?
    var last: Date?
    let stick = ArcadeStick(horizontal: true)
    let tilt = ArcadeTilt()
}

struct AliensGame: View {
    private enum Phase { case ready, playing, paused, over }

    @State private var world = AlienWorld()
    @State private var control = AliensControl()
    @State private var field = AliensField()
    @State private var phase = Phase.ready
    @State private var score = 0
    @State private var record = false
    @State private var redraw = 0
    @AppStorage(PhoneAliens.bestKey, store: PuzzleProgress.shared.defaults) private var best = 0
    @AppStorage(ArcadeControl.key) private var mode = ArcadeControl.initial
    private var usesStick: Bool { mode == .stick }
    private var usesTilt: Bool { mode == .tilt && ArcadeTilt.available }
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss

    #if DEBUG
    /// NR_DEMO=1: arranca sola con el piloto automático (capturas y medida de dibujados/s).
    private let demo = ProcessInfo.processInfo.environment["NR_DEMO"] == "1"
    #endif

    var body: some View {
        GeometryReader { geo in
            let layout = AliensField(
                full: CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                             height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom),
                safe: geo.safeAreaInsets)
            TimelineView(.animation(paused: phase != .playing || scene != .active)) { timeline in
                let frame = timeline.date
                Canvas { ctx, size in
                    _ = (redraw, frame)
                    #if DEBUG
                    ArcadeProbe.shared.draws += 1
                    #endif
                    draw(&ctx, size: size)
                }
                .onChange(of: timeline.date) { _, now in tick(now) }
            }
            .contentShape(Rectangle())
            .gesture(drag)
            .overlay(alignment: .topLeading) { buttons }
            .overlay { panel }
            .ignoresSafeArea()
            .onAppear { apply(layout, restart: true) }
            .onChange(of: layout) { _, new in control.tilt.recalibrate(); apply(new, restart: phase == .ready || phase == .over) }
            .onChange(of: mode) { control.stick.release(); control.finger = nil; apply(field, restart: phase == .ready) }
        }
        .background(Color(hex: 0x0B0E18).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .arcadeTilt(control.tilt, on: usesTilt && scene == .active, playing: phase == .playing)
        .onChange(of: scene) { _, new in
            if new != .active {
                control.last = nil
                if phase == .playing { phase = .paused }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PhoneAliens.title)
        .accessibilityValue(AppLanguage.text("\(score) puntos", "\(score) points"))
    }

    // MARK: Campo

    private func apply(_ layout: AliensField, restart: Bool) {
        field = layout
        guard layout.logical.width > 0 else { return }
        world.big = true
        world.entries = true
        world.extras = true
        world.drawsHUD = false
        world.speedScale = 1.6
        world.topInset = (layout.safe.top + 50) / layout.scale
        world.bottomInset = (layout.safe.bottom + max(110, usesStick ? ArcadeStick.reserve(in: layout.full) + 14 : 0)) / layout.scale
        world.drawsBackground = false
        world.sideMargin = layout.originX / layout.scale
        if restart {
            world.reset(size: layout.logical)
            if phase == .over { phase = .ready }
        } else {
            world.resize(layout.logical)
        }
        redraw += 1
        #if DEBUG
        if demo || ArcadeProbe.shared.fps, phase == .ready { begin() }
        #endif
    }

    // MARK: Dibujo

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        guard field.logical.width > 0 else { return }
        // El espacio llena la ventana aunque el campo sea más estrecho (Duo abierto, iPad).
        var sky = ctx
        sky.scaleBy(x: field.scale, y: field.scale)
        world.drawBackground(&sky, size: CGSize(width: size.width / field.scale, height: size.height / field.scale))
        var g = ctx
        g.translateBy(x: field.originX, y: 0)
        g.scaleBy(x: field.scale, y: field.scale)
        world.draw(&g, size: field.logical)

        guard phase == .playing || phase == .paused else { return }
        let y = field.hudY, left = field.safe.leading + 68, right = size.width - field.safe.trailing - 68
        ctx.draw(Text("\(world.score)").font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundColor(.white),
                 at: CGPoint(x: left, y: y), anchor: .leading)
        world.boosts.drawBars(in: &ctx, origin: CGPoint(x: left, y: y + 17), width: 70, height: 5)
        ctx.draw(Text(AppLanguage.text("Oleada \(world.wave)", "Wave \(world.wave)")).font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6)), at: CGPoint(x: size.width / 2, y: y))
        for i in 0..<max(0, world.lives) {
            let x = right - CGFloat(i) * 24 - 10, s: CGFloat = 2.1
            var heart = Path()
            heart.move(to: CGPoint(x: x, y: y + 4 * s))
            heart.addCurve(to: CGPoint(x: x, y: y - 2 * s), control1: CGPoint(x: x - 7 * s, y: y), control2: CGPoint(x: x - 3 * s, y: y - 6 * s))
            heart.addCurve(to: CGPoint(x: x, y: y + 4 * s), control1: CGPoint(x: x + 3 * s, y: y - 6 * s), control2: CGPoint(x: x + 7 * s, y: y))
            ctx.fill(heart, with: .color(Color(hex: 0xF0766B)))
        }
        if usesStick { control.stick.draw(in: &ctx, size: size, safe: field.safe) }
    }

    // MARK: Botones y paneles

    @ViewBuilder private var buttons: some View {
        HStack {
            glassButton("chevron.left", label: AppLanguage.text("Salir", "Exit")) { dismiss() }
            Spacer()
            if phase == .playing {
                glassButton("pause.fill", label: AppLanguage.text("Pausa", "Pause")) { phase = .paused }
            }
        }
        .padding(.leading, field.safe.leading + 14)
        .padding(.trailing, field.safe.trailing + 14)
        .padding(.top, field.hudY - 20)
    }

    private func glassButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .glassEffect(.clear.interactive(), in: .circle)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var panel: some View {
        switch phase {
        case .playing:
            EmptyView()
        case .ready:
            VStack(spacing: PZSpace.sm) {
                Text(PhoneAliens.title).font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PhoneAliens.color)
                Label(usesTilt ? AppLanguage.text("Inclina para mover la nave", "Tilt to move the ship")
                      : usesStick ? AppLanguage.text("Joystick para mover la nave", "Joystick to move the ship")
                      : AppLanguage.text("Desliza para mover la nave", "Slide to move the ship"), systemImage: mode.icon)
                if usesTilt { Label(ArcadeControl.tiltHint, systemImage: "scope") }
                Label(AppLanguage.text("Dispara sola", "It fires by itself"), systemImage: "scope")
                Label(AppLanguage.text("Nodriza cada 5 oleadas", "Mothership every 5 waves"), systemImage: "exclamationmark.triangle.fill")
                Text(AppLanguage.text("Toca para empezar", "Tap to start"))
                    .font(PZFont.caption).foregroundStyle(PZColor.inkSecondary).padding(.top, PZSpace.xs)
                if best > 0 {
                    Text(AppLanguage.text("Récord: \(best)", "Best: \(best)")).font(PZFont.caption).foregroundStyle(PZColor.inkSecondary)
                }
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(PZColor.ink)
            .padding(PZSpace.xl)
            .background(PZColor.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(PZSpace.xl)
            .allowsHitTesting(false)
            // Fuera de la tarjeta: ella deja pasar el toque de empezar.
            .overlay(alignment: .bottom) { ArcadeControlPicker(color: PhoneAliens.color).offset(y: 36) }
        case .paused:
            card {
                Text(AppLanguage.text("Pausa", "Paused")).font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(PZColor.ink)
                Button(AppLanguage.text("Seguir", "Resume")) { control.last = nil; control.stick.release(); control.tilt.recalibrate(); phase = .playing }
                    .buttonStyle(.borderedProminent).tint(PhoneAliens.color).foregroundStyle(.black)
                ArcadeControlPicker(color: PhoneAliens.color)
                Button(AppLanguage.text("Salir", "Exit")) { dismiss() }.tint(PZColor.inkSecondary)
            }
        case .over:
            card {
                Text("\(score)").font(.system(size: 56, weight: .heavy, design: .rounded)).foregroundStyle(PhoneAliens.color)
                Text(AppLanguage.text("Oleada \(world.wave)", "Wave \(world.wave)")).font(PZFont.body).foregroundStyle(PZColor.inkSecondary)
                Text(record ? AppLanguage.text("¡Nuevo récord!", "New best!") : AppLanguage.text("Récord: \(best)", "Best: \(best)"))
                    .font(PZFont.body).foregroundStyle(record ? PZColor.success : PZColor.inkSecondary)
                Button(AppLanguage.text("Otra vez", "Again")) { world.reset(size: field.logical); begin() }
                    .buttonStyle(.borderedProminent).tint(PhoneAliens.color).foregroundStyle(.black)
                Button(AppLanguage.text("Salir", "Exit")) { dismiss() }.tint(PZColor.inkSecondary)
            }
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: PZSpace.md, content: content)
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .padding(PZSpace.xl)
            .frame(minWidth: 220)
            .background(PZColor.surface.opacity(0.95), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: Dedo

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard phase == .playing else { return }
                if usesStick { control.stick.move(from: v.startLocation, to: v.location, rest: ArcadeStick.rest(in: field.full, safe: field.safe)) } else if !usesTilt { control.finger = v.location.x }
            }
            .onEnded { _ in
                control.finger = nil
                control.stick.release()
                if phase == .ready { begin() }
            }
    }

    /// Lleva la nave hacia la vertical del dedo, deprisa pero sin teletransportarla.
    private func follow(dt: CGFloat) {
        if usesTilt {
            var level: CGFloat = 0          // aquí solo cuenta el lado
            control.tilt.step(x: &control.x, y: &level, dt: dt)
            return
        }
        if usesStick {
            control.x = min(1, max(0, control.x + control.stick.vector.dx * max(230, field.logical.width - 32) * dt / max(1, field.logical.width - 32)))
            return
        }
        guard let finger = control.finger, field.logical.width > 0 else { return }
        let span = max(1, field.logical.width - 32)
        let want = min(1, max(0, ((finger - field.originX) / field.scale - 16) / span))
        let reach = 1600 * dt / field.scale / span
        control.x += max(-reach, min(reach, want - control.x))
    }

    // MARK: Bucle

    private func begin() {
        control.tilt.recalibrate()
        score = 0; record = false
        control.x = 0.5; control.last = nil; control.finger = nil; control.stick.release()
        phase = .playing
    }

    private func tick(_ now: Date) {
        guard phase == .playing else { return }
        #if DEBUG
        ArcadeProbe.shared.tick(now)
        #endif
        defer { control.last = now }
        guard let last = control.last else { return }
        let dt = CGFloat(min(1.0 / 20, max(0, now.timeIntervalSince(last))))
        #if DEBUG
        if demo {
            let want = world.autopilot()
            control.x = min(1, max(0, control.x + max(-1.8 * dt, min(1.8 * dt, want - control.x))))
        }
        #endif
        follow(dt: dt)
        switch world.step(dt: dt, input: control.x) {
        case .none, .detent, .notch, .success: break
        case .bonus: PZHaptics.tick()
        case .hit: PZHaptics.warning()
        case .dead:
            phase = .over
            score = world.score
            record = score > best
            if record { best = score; PZHaptics.success() } else { PZHaptics.error() }
            GameCenter.submit(score, board: GameCenterBoards.arcade(GameCenterBoards.phoneAliens))
        }
        if world.score != score { score = world.score }
    }
}
#endif
