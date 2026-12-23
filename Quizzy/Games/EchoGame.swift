#if os(iOS)
//
//  EchoGame.swift — Kuizzy (iPhone / iPad)
//  Eco en el iPhone (desde 2026-12-23). El juego es `EchoWorld`, el MISMO motor del reloj
//  (`QuizzyWatch/WatchEchoView.swift`, compartido por `project.yml`): mismas reglas, tiempos y tabla de Game Center.
//  Aquí solo va lo propio del iPhone: el tablero, cuadrado y centrado, a escala de la ventana; un aviso de a quién
//  le toca, y las pantallas de inicio, pausa y final, como en los demás arcades.
//  OJO: el cierre del `Canvas` captura la fecha del fotograma (ver nota de `WatchArcade.swift`).
//

import SwiftUI

enum PhoneEcho {
    static let bestKey = "arcade.echo.best"
    static var title: String { WatchEcho.info.title }
    static var color: Color { WatchEcho.info.color }
    static var blurb: String { AppLanguage.text("Mira la secuencia y repítela", "Watch the sequence and repeat it") }
}

private struct EchoField: Equatable {
    var full: CGSize = .zero
    var scale: CGFloat = 1
    var logical: CGSize = .zero
    var safe = EdgeInsets()
    /// Tablero en puntos de pantalla.
    var board: CGRect = .zero
    /// Lado del tablero en el motor (el del reloj): símbolos, huecos y esquinas salen de ahí.
    static let side: CGFloat = 200

    init() {}
    init(full: CGSize, safe: EdgeInsets) {
        self.full = full
        self.safe = safe
        // Arriba, botones y aviso; tumbado el aviso va a la izquierda y el tablero sube.
        let wide = full.width > full.height
        let top = safe.top + (wide ? 12 : 116), bottom = full.height - safe.bottom - (wide ? 12 : 24)
        let side = min(bottom - top, full.width - safe.leading - safe.trailing - (wide ? 340 : 32), 620)
        guard side > 0 else { return }
        scale = side / Self.side
        logical = CGSize(width: full.width / scale, height: full.height / scale)
        board = CGRect(x: (full.width - side) / 2, y: top + (bottom - top - side) / 2, width: side, height: side)
    }
    var hudY: CGFloat { safe.top + 24 }
    var isWide: Bool { full.width > full.height }
    var logicalBoard: CGRect {
        CGRect(x: board.minX / scale, y: board.minY / scale, width: Self.side, height: Self.side)
    }
}

private final class EchoControl {
    var last: Date?
    var pressed = false
}

struct EchoGame: View {
    private enum Phase { case ready, playing, paused, over }

    @State private var world = EchoWorld()
    @State private var control = EchoControl()
    @State private var sound: EchoSound?
    @State private var field = EchoField()
    @State private var phase = Phase.ready
    @State private var score = 0
    @State private var record = false
    @State private var redraw = 0
    @AppStorage(PhoneEcho.bestKey, store: PuzzleProgress.shared.defaults) private var best = 0
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss

    #if DEBUG
    /// NR_DEMO=1: arranca sola con el piloto automático (falla en la ronda 7).
    private let demo = ProcessInfo.processInfo.environment["NR_DEMO"] == "1"
    #endif

    var body: some View {
        GeometryReader { geo in
            let layout = EchoField(
                full: CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                             height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom),
                safe: geo.safeAreaInsets)
            TimelineView(.animation(paused: phase != .playing || scene != .active)) { timeline in
                let frame = timeline.date
                Canvas { ctx, size in
                    _ = (redraw, frame)
                    draw(&ctx, size: size)
                }
                .onChange(of: timeline.date) { _, now in tick(now) }
            }
            .contentShape(Rectangle())
            .gesture(touch)
            .overlay { keys }
            .overlay(alignment: .topLeading) { buttons }
            .overlay { panel }
            .ignoresSafeArea()
            .onAppear { prepareSound(); apply(layout, restart: true) }
            .onChange(of: layout) { _, new in apply(new, restart: phase == .ready) }
        }
        .background(WatchEcho.backdrop.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: scene) { _, new in
            if new != .active, phase == .playing { pause() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PhoneEcho.title)
        .accessibilityValue(AppLanguage.text("\(score) puntos", "\(score) points"))
    }

    // MARK: Campo

    private func prepareSound() {
        guard sound == nil else { return }
        let sound = EchoSound()
        self.sound = sound
        world.onTone = { tone in MainActor.assumeIsolated { sound.play(tone) } }
    }

    private func apply(_ layout: EchoField, restart: Bool) {
        field = layout
        guard layout.logical.width > 0 else { return }
        world.frame = layout.logicalBoard
        if restart { world.reset(size: layout.logical) } else { world.resize(layout.logical) }
        redraw += 1
        #if DEBUG
        if demo, phase == .ready { begin() }
        #endif
    }

    // MARK: Dibujo

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        guard field.logical.width > 0 else { return }
        var g = ctx
        g.scaleBy(x: field.scale, y: field.scale)
        world.draw(&g, size: field.logical)

        guard phase == .playing || phase == .paused else { return }
        ctx.draw(Text("\(world.score)").font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundColor(.white),
                 at: CGPoint(x: field.safe.leading + 68, y: field.hudY), anchor: .leading)
        let mine = world.phase == .listen
        let notice: String? = switch world.phase {
        case .show: AppLanguage.text("Mira", "Watch")
        case .listen: AppLanguage.text("Te toca", "Your turn")
        case .pause: world.score > 0 ? AppLanguage.text("¡Bien!", "Good!") : AppLanguage.text("Mira", "Watch")
        case .fail: AppLanguage.text("Era esta", "It was this one")
        }
        if let notice {
            let at = field.isWide ? CGPoint(x: (field.safe.leading + field.board.minX) / 2, y: field.board.midY)
                                  : CGPoint(x: field.board.midX, y: max(field.hudY + 52, field.board.minY - 48))
            ctx.draw(Text(notice).font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundColor(.white.opacity(mine ? 1 : 0.65)), at: at)
        }
    }

    // MARK: Teclas para VoiceOver (el toque normal lo recoge el gesto)

    @ViewBuilder private var keys: some View {
        if phase == .playing {
            let names = [AppLanguage.text("Verde", "Green"), AppLanguage.text("Rojo", "Red"), AppLanguage.text("Amarillo", "Yellow"), AppLanguage.text("Azul", "Blue")]
            let b = field.board
            ForEach(0..<4, id: \.self) { i in
                Color.clear
                    .frame(width: b.width / 2, height: b.height / 2)
                    .accessibilityElement()
                    .accessibilityLabel(names[i])
                    .accessibilityAddTraits([.isButton, .playsSound])
                    .accessibilityAction { press(at: center(i)); release() }
                    .position(center(i))
            }
            .allowsHitTesting(false)
        }
    }

    private func center(_ i: Int) -> CGPoint {
        CGPoint(x: field.board.minX + field.board.width * (i % 2 == 0 ? 0.25 : 0.75), y: field.board.minY + field.board.height * (i < 2 ? 0.25 : 0.75))
    }

    // MARK: Botones y paneles

    @ViewBuilder private var buttons: some View {
        HStack {
            glassButton("chevron.left", label: AppLanguage.text("Salir", "Exit")) { dismiss() }
            Spacer()
            if phase == .playing {
                glassButton("pause.fill", label: AppLanguage.text("Pausa", "Pause")) { pause() }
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
                Text(PhoneEcho.title).font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PhoneEcho.color)
                Label(AppLanguage.text("Mira las luces", "Watch the lights"), systemImage: "eye.fill")
                Label(AppLanguage.text("Repítelas en orden", "Repeat them in order"), systemImage: "hand.tap.fill")
                Label(AppLanguage.text("Cada ronda, una más", "One more each round"), systemImage: "plus")
                Text(AppLanguage.text("Toca para empezar", "Tap to start"))
                    .font(PZFont.caption).foregroundStyle(PZColor.inkSecondary).padding(.top, PZSpace.xs)
                if best > 0 {
                    Text(AppLanguage.text("Récord: \(best)", "Best: \(best)")).font(PZFont.caption).foregroundStyle(PZColor.inkSecondary)
                }
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(PZColor.ink)
            .padding(PZSpace.xl)
            .background(PZColor.surface.opacity(0.98), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(PZSpace.xl)
            .allowsHitTesting(false)
        case .paused:
            card {
                Text(AppLanguage.text("Pausa", "Paused")).font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(PZColor.ink)
                Button(AppLanguage.text("Seguir", "Resume")) { control.last = nil; phase = .playing }
                    .buttonStyle(.borderedProminent).tint(PhoneEcho.color).foregroundStyle(.black)
                Button(AppLanguage.text("Salir", "Exit")) { dismiss() }.tint(PZColor.inkSecondary)
            }
        case .over:
            card {
                Text("\(score)").font(.system(size: 56, weight: .heavy, design: .rounded)).foregroundStyle(PhoneEcho.color)
                Text(record ? AppLanguage.text("¡Nuevo récord!", "New best!") : AppLanguage.text("Récord: \(best)", "Best: \(best)"))
                    .font(PZFont.body).foregroundStyle(record ? PZColor.success : PZColor.inkSecondary)
                Button(AppLanguage.text("Otra vez", "Again")) { world.reset(size: field.logical); begin() }
                    .buttonStyle(.borderedProminent).tint(PhoneEcho.color).foregroundStyle(.black)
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

    // MARK: Dedo: la tecla responde al apoyar, no al levantar

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard phase == .playing, !control.pressed else { return }
                control.pressed = true
                press(at: v.startLocation)
            }
            .onEnded { _ in
                control.pressed = false
                if phase == .ready { begin() } else if phase == .playing { release() }
            }
    }

    private func press(at p: CGPoint) { world.press(true, at: CGPoint(x: p.x / field.scale, y: p.y / field.scale)) }
    private func release() { world.press(false, at: .zero) }

    // MARK: Bucle

    private func begin() {
        score = 0; record = false
        control.last = nil; control.pressed = false
        phase = .playing
    }

    private func pause() {
        release()
        control.last = nil; control.pressed = false
        phase = .paused
    }

    private func tick(_ now: Date) {
        guard phase == .playing else { return }
        defer { control.last = now }
        guard let last = control.last else { return }
        let dt = CGFloat(min(1.0 / 20, max(0, now.timeIntervalSince(last))))
        #if DEBUG
        if demo { _ = world.autopilot() }
        #endif
        switch world.step(dt: dt, input: 0.5) {
        case .none, .detent, .notch, .bonus: break
        case .success: PZHaptics.success()
        case .hit: PZHaptics.warning()
        case .dead:
            phase = .over
            score = world.score
            record = score > best
            if record { best = score; PZHaptics.success() } else { PZHaptics.error() }
            GameCenter.submit(score, board: GameCenterBoards.arcade(GameCenterBoards.echo))
        }
        if world.score != score { score = world.score }
    }
}
#endif
