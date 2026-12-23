#if os(iOS)
//
//  LeaksGame.swift — Kuizzy (iPhone / iPad)
//  Goteras en el iPhone (desde 2026-12-13). El juego es `LeakWorld`, el MISMO motor del reloj
//  (`QuizzyWatch/WatchLeaksView.swift`, compartido por `project.yml`), con sus opciones de iPhone.
//  Aquí va lo propio del iPhone:
//   · Dibujo con ilustraciones (sótano, fontanero, bidón, gota, charco, junta) en `Assets.xcassets`
//     (`leaks-*`), generadas con Codex (encargo en `Tools/leaks-art/BRIEF.md`). El reloj sigue con
//     sus formas en Canvas.
//   · Campo lógico de 200 pt de ancho escalado a la pantalla. En apaisado el campo se ensancha
//     (como Escuadrón), sin bandas.
//   · Control: el fontanero va hacia el dedo (en cualquier parte de la pantalla), deprisa pero sin
//     teletransportarse. Los bidones quedan en los bordes: llevar el dedo al borde = vaciar.
//   · La caída de las gotas es más larga que en el reloj y se acelera en proporción
//     (`LeakWorld.speedScale`) para que el tiempo de reacción sea el mismo.
//  Récord en Game Center: `kuizzy.arcade.leaks.phone` (el del reloj es `kuizzy.arcade.leaks`).
//  Misma estructura que `SquadronGame.swift` (botones de cristal, pausa automática al salir de la app).
//  OJO: el cierre del `Canvas` captura la fecha del fotograma (ver nota de `WatchArcade.swift`).
//

import SwiftUI

enum PhoneLeaks {
    static let bestKey = "arcade.leaks.best"
    static var title: String { WatchLeaks.info.title }
    static var color: Color { WatchLeaks.info.color }
    static var blurb: String { AppLanguage.text("Recoge las gotas y vacía el cubo en los bidones", "Catch the drops and empty the bucket into the barrels") }
}

/// Medidas de las ilustraciones (fracciones de la imagen ya recortada), para casar el dibujo con el
/// motor: la boca del cubo es donde el motor recoge las gotas.
enum LeaksArt {
    /// Fontanero: proporción ancho/alto, y la boca del cubo (centro y ancho) en fracciones de la imagen.
    static let plumberAspect: CGFloat = 214.0 / 600.0
    static let mouthX: CGFloat = 0.5
    static let mouthY: CGFloat = 0.045
    static let mouthWidth: CGFloat = 0.71
    /// Ancho de la boca del cubo en el campo lógico (el motor recoge a ±16; la boca se pinta algo
    /// mayor que su media boca de 13 para que lo que se ve entrar, entre).
    static let mouthLogical: CGFloat = 30
    static let barrelAspect: CGFloat = 205.0 / 256.0
    static let barrelWidth: CGFloat = 34
    static let dropAspect: CGFloat = 67.0 / 96.0
    static let splashAspect: CGFloat = 256.0 / 65.0
    static let jointWidth: CGFloat = 26
    static let jointAspect: CGFloat = 127.0 / 100.0
    /// Fondo: dónde empieza el suelo (fracción del alto) en `leaks-bg` (medido: 1003 de 1200).
    static let bgFloor: CGFloat = 0.836
    /// El suelo del dibujo queda este tanto por encima del del motor: los pies pisan baldosa.
    static let bgFloorLift: CGFloat = 8
    static let bgAspect: CGFloat = 1024.0 / 1536.0
}

private struct LeaksField: Equatable {
    var full: CGSize = .zero
    var scale: CGFloat = 1
    var logical: CGSize = .zero
    var safe = EdgeInsets()

    static let maxLogicalWidth: CGFloat = 420

    init() {}
    init(full: CGSize, safe: EdgeInsets) {
        self.full = full
        self.safe = safe
        guard full.width > 0, full.height > 0 else { return }
        scale = max(min(full.width / 200, full.height / 300), full.width / Self.maxLogicalWidth)
        logical = CGSize(width: full.width / scale, height: full.height / scale)
    }
    var hudY: CGFloat { safe.top + 24 }
}

/// Dedo, fuera de SwiftUI: cambia en cada evento y no debe reconstruir la vista.
private final class LeaksControl {
    var x: CGFloat = 0.5
    var finger: CGFloat?
    var last: Date?
    let stick = ArcadeStick(horizontal: true)
    let tilt = ArcadeTilt()
    /// Para el dibujo: hacia dónde camina y cuánto (balanceo).
    var walk: CGFloat = 0
    var stride: CGFloat = 0
    /// Agua del cubo para el dibujo (2026-12-20): nivel que sigue a `fill` con suavidad, salpicón al
    /// entrar una gota y el último `fill` visto para detectarlo.
    var level: CGFloat = 0
    var splash: CGFloat = 0
    var lastFill = 0
}

struct LeaksGame: View {
    private enum Phase { case ready, playing, paused, over }

    @State private var world = LeakWorld()
    @State private var control = LeaksControl()
    @State private var field = LeaksField()
    @State private var phase = Phase.ready
    @State private var score = 0
    @State private var record = false
    @State private var redraw = 0
    /// Momento del último fallo: el fontanero sale empapado un rato.
    @State private var soakedUntil: CGFloat = -1
    @AppStorage(PhoneLeaks.bestKey, store: PuzzleProgress.shared.defaults) private var best = 0
    @AppStorage(ArcadeControl.key) private var mode = ArcadeControl.initial
    private var usesStick: Bool { mode == .stick }
    private var usesTilt: Bool { mode == .tilt && ArcadeTilt.available }
    @Environment(\.scenePhase) private var scene
    @Environment(\.dismiss) private var dismiss

    #if DEBUG
    /// NR_DEMO=1: arranca sola con el piloto automático (capturas y medida de dibujados/s).
    private let demo = ProcessInfo.processInfo.environment["NR_DEMO"] == "1"
    /// NR_DEMO_FOR=n (con NR_DEMO=1): el piloto suelta el mando a los n s y la partida acaba con puntos
    /// (para comprobar el envío a Game Center: con 0 puntos no se envía nada).
    private let demoFor = ProcessInfo.processInfo.environment["NR_DEMO_FOR"].flatMap(Double.init).map { CGFloat($0) }
    #endif

    /// Del dedo a la entrada del motor: el fontanero se coloca bajo el dedo.
    private var span: CGFloat { max(1, field.logical.width - 2 * world.barrelInset - 4) }

    var body: some View {
        GeometryReader { geo in
            let layout = LeaksField(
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
        .background(Color(hex: 0x1B1620).ignoresSafeArea())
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
        .accessibilityLabel(PhoneLeaks.title)
        .accessibilityValue(AppLanguage.text("\(score) puntos", "\(score) points"))
    }

    // MARK: Campo

    private func apply(_ layout: LeaksField, restart: Bool) {
        field = layout
        guard layout.logical.width > 0 else { return }
        let h = layout.logical.height
        world.pipeY = (layout.safe.top + 58) / layout.scale + 18
        let reserve = usesStick ? ArcadeStick.reserve(in: layout.full) : 0
        world.floorInset = max(34, min(h * (reserve > 0 ? 0.2 : 0.14), (layout.safe.bottom + max(70, reserve)) / layout.scale))
        world.barrelInset = LeaksArt.barrelWidth / 2 + 6
        world.bucketRise = plumberHeight * (1 - LeaksArt.mouthY)   // la boca del cubo, medida en el dibujo
        // Caída del reloj: de la tubería (36) al cubo (223 − 24 − 36) ≈ 127 pt.
        let fall = max(60, h - world.floorInset - world.bucketRise - world.pipeY)
        world.speedScale = fall / 127
        if restart {
            world.reset(size: layout.logical)
            control.x = 0.5
            soakedUntil = -1
            if phase == .over { phase = .ready }
        } else {
            world.resize(layout.logical)
        }
        redraw += 1
        #if DEBUG
        if demo || ArcadeProbe.shared.fps, phase == .ready { begin() }
        #endif
    }

    /// Alto del fontanero en el campo: el que da a la boca del cubo su ancho lógico (~118). En un
    /// campo bajo (iPhone tumbado, ~190 de alto) se queda en el 42 % del alto: si no, el cubo
    /// llegaría a la tubería y las gotas no tendrían recorrido. Ahí la boca se pinta algo menor
    /// que la zona en la que recoge el motor (±16): juega a favor.
    private var plumberHeight: CGFloat {
        min(LeaksArt.mouthLogical / LeaksArt.mouthWidth / LeaksArt.plumberAspect, field.logical.height * 0.42)
    }

    // MARK: Dibujo

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        guard field.logical.width > 0 else { return }
        var g = ctx
        g.scaleBy(x: field.scale, y: field.scale)
        drawScene(&g, size: field.logical)

        guard phase == .playing || phase == .paused else { return }
        let y = field.hudY, left = field.safe.leading + 68, right = size.width - field.safe.trailing - 68
        ctx.draw(Text("\(world.score)").font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundColor(.white),
                 at: CGPoint(x: left, y: y), anchor: .leading)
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

    private func drawScene(_ ctx: inout GraphicsContext, size: CGSize) {
        let floorY = world.floorY
        let bgFloorY = floorY - LeaksArt.bgFloorLift
        // Fondo: el suelo del dibujo casa con el del motor; cubre todo el lienzo.
        var bgW = size.width
        bgW = max(bgW, bgFloorY / (LeaksArt.bgFloor / LeaksArt.bgAspect))
        bgW = max(bgW, (size.height - bgFloorY) / ((1 - LeaksArt.bgFloor) / LeaksArt.bgAspect))
        let bgH = bgW / LeaksArt.bgAspect
        ctx.draw(Image("leaks-bg"), in: CGRect(x: (size.width - bgW) / 2, y: bgFloorY - LeaksArt.bgFloor * bgH, width: bgW, height: bgH))
        // Penumbra de arriba para que marcador y tubería se lean.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: world.pipeY + 30)),
                 with: .linearGradient(Gradient(colors: [.black.opacity(0.45), .clear]), startPoint: .zero, endPoint: CGPoint(x: 0, y: world.pipeY + 30)))

        // Tubería de acero de pared a pared, con abrazaderas al techo.
        let pipe = CGRect(x: -4, y: world.pipeY - 5, width: size.width + 8, height: 10)
        for bx in [size.width * 0.12, size.width * 0.5, size.width * 0.88] {
            ctx.fill(Path(CGRect(x: bx - 1.5, y: -10, width: 3, height: world.pipeY + 6)), with: .color(Color(hex: 0x3B4250)))
            ctx.fill(Path(roundedRect: CGRect(x: bx - 4, y: pipe.minY - 1.5, width: 8, height: pipe.height + 3), cornerRadius: 1.5), with: .color(Color(hex: 0x4A5262)))
        }
        ctx.fill(Path(roundedRect: pipe, cornerRadius: 5),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0xC3CBD8), Color(hex: 0x8D97A8), Color(hex: 0x4F586A)]),
                                       startPoint: CGPoint(x: 0, y: pipe.minY), endPoint: CGPoint(x: 0, y: pipe.maxY)))
        ctx.fill(Path(CGRect(x: pipe.minX, y: pipe.minY + 2, width: pipe.width, height: 1.2)), with: .color(.white.opacity(0.45)))
        for c in world.columns.indices {
            let w = LeaksArt.jointWidth, h = w / LeaksArt.jointAspect
            // El tubo pasa por el centro del cuerpo de la junta (la llave asoma por arriba).
            ctx.draw(Image("leaks-joint"), in: CGRect(x: world.x(c) - w / 2, y: world.pipeY - h * 0.62, width: w, height: h))
        }

        // Charcos de los fallos.
        for p in world.puddles {
            let w: CGFloat = 46, h = w / LeaksArt.splashAspect
            var c = ctx
            c.opacity = Double(min(1, p.life))
            c.draw(Image("leaks-splash"), in: CGRect(x: p.x - w / 2, y: floorY - h * 0.75, width: w, height: h))
        }

        // Bidones, con un «+» que sube al vaciar.
        for (left, bx) in [(true, world.barrelInset), (false, size.width - world.barrelInset)] {
            let w = LeaksArt.barrelWidth, h = w / LeaksArt.barrelAspect
            let rect = CGRect(x: bx - w / 2, y: floorY - h + 2, width: w, height: h)
            ctx.draw(Image("leaks-barrel"), in: rect)
            if world.pour > 0, left == world.pourLeft {
                let rise = (0.45 - world.pour) * 40
                ctx.draw(Text("+").font(.system(size: 22, weight: .black, design: .rounded)).foregroundColor(WatchLeaks.water),
                         at: CGPoint(x: bx, y: rect.minY - 12 - rise))
            }
        }

        // Gotas: crecen en la junta antes de soltarse.
        for d in world.drops {
            let dx = world.x(d.col)
            let h: CGFloat = d.grow < 1 ? 4 + 9 * d.grow : 13
            let w = h * LeaksArt.dropAspect
            let cy = d.grow < 1 ? world.pipeY + 8 + h * 0.5 : d.y
            ctx.draw(Image("leaks-drop"), in: CGRect(x: dx - w / 2, y: cy - h / 2, width: w, height: h))
        }

        if world.lives > 0 { drawPlumber(&ctx) }
        drawSparks(&ctx)
    }

    private func drawPlumber(_ ctx: inout GraphicsContext) {
        let h = plumberHeight, w = h * LeaksArt.plumberAspect
        let feet = CGPoint(x: world.plumberX, y: world.floorY + 1)
        let soaked = world.time < soakedUntil
        // Balanceo al andar: se inclina hacia donde va y rebota un poco.
        let bob = abs(sin(control.stride * 0.9)) * min(1, abs(control.walk) * 3) * 2.2
        var c = ctx
        c.translateBy(x: feet.x, y: feet.y - bob)
        c.rotate(by: .degrees(Double(max(-1, min(1, control.walk * 2))) * 4))
        // Sombra en el suelo.
        ctx.fill(Path(ellipseIn: CGRect(x: feet.x - w * 0.32, y: world.floorY - 2.5, width: w * 0.64, height: 6)), with: .color(.black.opacity(0.35)))
        let rect = CGRect(x: -LeaksArt.mouthX * w, y: -h, width: w, height: h)
        c.draw(Image(soaked ? "leaks-plumber-soaked" : "leaks-plumber"), in: rect)
        // Agua en el cubo (rehecho el 2026-12-20; antes una elipse que cambiaba de tamaño a saltos). Se dibuja
        // recortada a la boca del cubo: con poco nivel la superficie queda al fondo y estrecha, y sube y se
        // ensancha hasta el borde. Se inclina al andar, se ondula con cada gota y, lleno, late en rojo.
        let level = control.level
        if level > 0.01 {
            let mouth = CGRect(x: rect.minX + LeaksArt.mouthX * w - w * 0.33, y: rect.minY + h * 0.012,
                               width: w * 0.66, height: h * 0.082)
            var water = c
            water.clip(to: Path(ellipseIn: mouth))
            let sw = mouth.width * (0.72 + 0.28 * level), sh = mouth.height * (0.55 + 0.45 * level)
            let center = CGPoint(x: mouth.midX, y: mouth.midY + (1 - level) * mouth.height * 0.62)
            let wobble = sin(world.time * 22) * control.splash * 5
            let tilt = Angle.degrees(Double(max(-1, min(1, control.walk * 2.5)) * -7 + wobble))
            let full = world.fill >= LeakWorld.capacity
            let pulse = full ? (0.5 + 0.5 * sin(world.time * 9)) : 0
            let tone = WatchLeaks.water.mix(with: Color(hex: 0xF0766B), by: pulse * 0.85)
            water.translateBy(x: center.x, y: center.y)
            water.rotate(by: tilt)
            let surface = CGRect(x: -sw / 2, y: -sh / 2, width: sw, height: sh)
            // Cuerpo del agua: algo más oscuro hacia abajo, para que no parezca una pegatina.
            water.fill(Path(ellipseIn: surface.offsetBy(dx: 0, dy: sh * 0.25)), with: .color(tone.mix(with: .black, by: 0.3)))
            water.fill(Path(ellipseIn: surface), with: .linearGradient(Gradient(colors: [tone.mix(with: .white, by: 0.2), tone]),
                                                                        startPoint: CGPoint(x: 0, y: -sh / 2), endPoint: CGPoint(x: 0, y: sh / 2)))
            // Onda que se abre desde el centro al entrar una gota.
            if control.splash > 0 {
                let k = 1 - control.splash
                let ring = CGRect(x: -sw * 0.45 * k, y: -sh * 0.45 * k, width: sw * 0.9 * k, height: sh * 0.9 * k)
                water.stroke(Path(ellipseIn: ring), with: .color(.white.opacity(0.7 * control.splash)), lineWidth: 1.4)
            }
            // Brillo.
            water.fill(Path(ellipseIn: CGRect(x: -sw * 0.32, y: -sh * 0.32, width: sw * 0.34, height: sh * 0.22)), with: .color(.white.opacity(0.4)))
            // Salpicón: tres gotitas que saltan por encima del borde y caen.
            if control.splash > 0 {
                let k = 1 - control.splash
                let rise = sin(k * .pi) * h * 0.12 + h * 0.02
                for (i, dx) in [-0.22, 0.04, 0.26].enumerated() {
                    let r = w * (0.026 - 0.005 * CGFloat(i))
                    let p = CGPoint(x: mouth.midX + mouth.width * CGFloat(dx) * (0.6 + k), y: center.y - rise * (1 - 0.25 * CGFloat(i)))
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(tone.opacity(Double(control.splash))))
                }
            }
        }
    }

    private func drawSparks(_ ctx: inout GraphicsContext) {
        for s in world.sparks {
            let r = 1.2 + s.life * 3.6
            ctx.fill(Path(ellipseIn: CGRect(x: s.p.x - r, y: s.p.y - r, width: r * 2, height: r * 2)),
                     with: .color(s.color.opacity(min(1, s.life * 3))))
        }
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
                Text(PhoneLeaks.title).font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(PhoneLeaks.color)
                Label(usesTilt ? AppLanguage.text("Inclina para mover el cubo", "Tilt to move the bucket")
                      : usesStick ? AppLanguage.text("Joystick para mover el cubo", "Joystick to move the bucket")
                      : AppLanguage.text("Desliza para mover el cubo", "Slide to move the bucket"), systemImage: mode.icon)
                if usesTilt { Label(ArcadeControl.tiltHint, systemImage: "scope") }
                Label(AppLanguage.text("Caben 3 gotas: vacíalo en un bidón", "It holds 3 drops: empty it into a barrel"), systemImage: "drop.fill")
                Label(AppLanguage.text("Lleno, vale más", "Fuller pays more"), systemImage: "star.fill")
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
            .overlay(alignment: .bottom) { ArcadeControlPicker(color: PhoneLeaks.color).offset(y: 36) }
        case .paused:
            card {
                Text(AppLanguage.text("Pausa", "Paused")).font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(PZColor.ink)
                Button(AppLanguage.text("Seguir", "Resume")) { control.last = nil; control.stick.release(); control.tilt.recalibrate(); phase = .playing }
                    .buttonStyle(.borderedProminent).tint(PhoneLeaks.color).foregroundStyle(.black)
                ArcadeControlPicker(color: PhoneLeaks.color)
                Button(AppLanguage.text("Salir", "Exit")) { dismiss() }.tint(PZColor.inkSecondary)
            }
        case .over:
            card {
                Text("\(score)").font(.system(size: 56, weight: .heavy, design: .rounded)).foregroundStyle(PhoneLeaks.color)
                Text(record ? AppLanguage.text("¡Nuevo récord!", "New best!") : AppLanguage.text("Récord: \(best)", "Best: \(best)"))
                    .font(PZFont.body).foregroundStyle(record ? PZColor.success : PZColor.inkSecondary)
                Button(AppLanguage.text("Otra vez", "Again")) { world.reset(size: field.logical); soakedUntil = -1; begin() }
                    .buttonStyle(.borderedProminent).tint(PhoneLeaks.color).foregroundStyle(.black)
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
                if phase == .ready { return }
                guard phase == .playing else { return }
                if usesStick { control.stick.move(from: v.startLocation, to: v.location, rest: ArcadeStick.rest(in: field.full, safe: field.safe)) } else if !usesTilt { control.finger = v.location.x }
            }
            .onEnded { _ in
                if phase == .ready { begin(); return }
                control.finger = nil
                control.stick.release()
            }
    }

    /// El fontanero va hacia el dedo a 700 pt lógicos/s como mucho (no se teletransporta).
    private func follow(dt: CGFloat) {
        if usesTilt {
            var level: CGFloat = 0          // aquí solo cuenta el lado
            control.tilt.step(x: &control.x, y: &level, dt: dt)
            return
        }
        if usesStick {
            // Más deprisa en campos anchos: de punta a punta, unos 0,9 s como mucho.
            control.x = min(1, max(0, control.x + control.stick.vector.dx * max(210, span * 1.1) * dt / span))
            return
        }
        guard let finger = control.finger else { return }
        let want = min(1, max(0, (finger / field.scale - world.barrelInset - 2) / span))
        let reach = 700 * dt / span
        control.x += max(-reach, min(reach, want - control.x))
    }

    // MARK: Bucle

    private func begin() {
        control.tilt.recalibrate()
        score = 0; record = false
        control.x = 0.5; control.last = nil; control.finger = nil; control.stick.release()
        soakedUntil = -1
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
        let before = control.x
        #if DEBUG
        if demo, demoFor.map({ world.time < $0 }) ?? true {
            let want = world.autopilot()
            control.x = min(1, max(0, control.x + max(-3 * dt, min(3 * dt, want - control.x))))
        }
        #endif
        follow(dt: dt)
        let moved = (control.x - before) * span
        control.walk = control.walk * 0.8 + (dt > 0 ? moved / dt / 700 : 0) * 0.2
        control.stride += abs(moved) * 0.35
        switch world.step(dt: dt, input: control.x) {
        case .none, .detent, .notch, .success: break
        case .bonus: PZHaptics.tick()
        case .hit:
            PZHaptics.warning()
            soakedUntil = world.time + 0.9
        case .dead:
            phase = .over
            score = world.score
            record = score > best
            if record { best = score; PZHaptics.success() } else { PZHaptics.error() }
            GameCenter.submit(score, board: GameCenterBoards.arcade(GameCenterBoards.phoneLeaks))
        }
        if world.score != score { score = world.score }
        // Agua del cubo: sube despacio tras cada gota (≈0,3 s) y se vacía algo más rápido al verter.
        let target = CGFloat(min(LeakWorld.capacity, world.fill)) / CGFloat(LeakWorld.capacity)
        if world.fill > control.lastFill { control.splash = 1 }
        control.lastFill = world.fill
        control.level += (target - control.level) * min(1, dt * (target < control.level ? 9 : 7))
        control.splash = max(0, control.splash - dt * 2.4)
    }
}
#endif
