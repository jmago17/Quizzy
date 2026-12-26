#if os(iOS)
//
//  PZFireworks.swift — Kuizzy
//  Fuegos artificiales a pantalla completa al ganar (rehechos el 2026-12-26; Josu: «un poco pobre»).
//  Una UIWindow propia, transparente y sin toques, por encima de todo. Las estrellas se simulan aquí, en puntos;
//  la luz (estelas, resplandor y velo de noche) la ponen los shaders de `PZFireworks.metal`.
//

import MetalKit
import UIKit

@MainActor enum PZFireworks {
    private static var window: UIWindow?
    private static var show: PZFireworksShow?

    /// `night`: cuánto se oscurece la pantalla detrás (arriba; abajo, la cuarta parte).
    static func launch(tint: UIColor, night: Float = 0.55) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) else { return }
        let w = PZPassthroughWindow(windowScene: scene)
        w.frame = scene.effectiveGeometry.coordinateSpace.bounds
        w.windowLevel = .alert + 1
        w.backgroundColor = .clear
        w.isUserInteractionEnabled = false

        let view = MTKView(frame: w.bounds)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.preferredFramesPerSecond = 60
        view.isUserInteractionEnabled = false
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        guard let s = PZFireworksShow(view: view, tint: tint, night: night) else { return }
        view.delegate = s
        s.onEnd = { finish(after: 0) }

        let vc = UIViewController()
        vc.view = view
        w.rootViewController = vc
        w.isHidden = false
        window = w
        show = s
    }

    /// Los apaga: al acabar, o antes si se cierra el resultado (que no tapen la partida siguiente).
    static func finish(after fade: TimeInterval = 0.3) {
        guard let w = window else { return }
        window = nil
        UIView.animate(withDuration: fade, animations: { w.alpha = 0 }) { _ in
            (w.rootViewController?.view as? MTKView)?.isPaused = true
            w.isHidden = true
            if window == nil { show = nil }
        }
    }
}

/// Ventana que nunca se queda con un toque: todo cae a la app de debajo.
private final class PZPassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
}

/// Igual que `FWStar` y `FWUniforms` en el `.metal`.
private struct GPUStar { var from, to: SIMD2<Float>; var color: SIMD4<Float>; var radius: Float }
private struct GPUUniforms { var size: SIMD2<Float>; var fade, veil: Float }

private struct Star {
    var position, velocity: SIMD2<Float>
    var last: SIMD2<Float>
    /// Color al nacer (tras el fogonazo blanco) y al apagarse.
    var color, endColor: SIMD3<Float>
    var radius: Float
    var age: Float = 0
    var life: Float
    /// Rozamiento por segundo y fracción de la gravedad.
    var drag: Float
    var gravity: Float
    var bright: Float = 1
    var tail: Tail = .none
    var isFlash = false

    /// Qué hace al final: nada, parpadear, partirse en cuatro, o soltar brasas mientras cae.
    enum Tail { case none, twinkle, split, embers }
}

private struct Rocket {
    var position, velocity: SIMD2<Float>
    var last: SIMD2<Float>
    var fuse: Float
    var shell: Shell
}

private struct Shell {
    enum Kind { case peony, saturn, willow, palm, crossette, crackle }
    var time: Float
    /// Dónde estalla (fracción de la ventana) y cuánto abre respecto a uno normal.
    var x, y: Float
    var size: Float
    var kind: Kind
    var color: Int
}

@MainActor private final class PZFireworksShow: NSObject, MTKViewDelegate {
    /// El guion: salva de entrada, un diálogo de lado a lado y traca final con un sauce grande.
    private static let program: [Shell] = [
        .init(time: 0.00, x: 0.50, y: 0.27, size: 1.15, kind: .peony, color: 0),
        .init(time: 0.22, x: 0.20, y: 0.36, size: 0.75, kind: .crackle, color: 2),
        .init(time: 0.36, x: 0.81, y: 0.18, size: 0.80, kind: .saturn, color: 1),
        .init(time: 1.00, x: 0.27, y: 0.17, size: 0.95, kind: .crossette, color: 3),
        .init(time: 1.28, x: 0.74, y: 0.33, size: 1.00, kind: .palm, color: 4),
        .init(time: 1.75, x: 0.47, y: 0.20, size: 0.95, kind: .peony, color: 1),
        .init(time: 2.05, x: 0.17, y: 0.30, size: 0.85, kind: .saturn, color: 0),
        .init(time: 2.60, x: 0.80, y: 0.22, size: 1.00, kind: .peony, color: 2),
        .init(time: 2.72, x: 0.22, y: 0.19, size: 1.00, kind: .peony, color: 0),
        .init(time: 2.84, x: 0.62, y: 0.38, size: 0.80, kind: .crackle, color: 3),
        .init(time: 2.96, x: 0.36, y: 0.37, size: 0.80, kind: .crossette, color: 1),
        .init(time: 3.12, x: 0.50, y: 0.20, size: 1.45, kind: .willow, color: 4),
    ]
    private static let length: Float = 6.4
    private static let maxStars = 4000
    private static let gravity: Float = 150

    var onEnd: (() -> Void)?

    private let queue: any MTLCommandQueue
    private let starPipe, trailPipe, blurPipe, compositePipe: any MTLRenderPipelineState
    /// Tres buffers: la GPU puede ir leyendo el del fotograma anterior.
    private let buffers: [any MTLBuffer]
    private var frame = 0
    private var trails: [any MTLTexture] = [], glows: [any MTLTexture] = []

    private var stars: [Star] = [], rockets: [Rocket] = []
    private var launched = 0
    private var time: Float = 0
    private var lastTick: CFTimeInterval?
    private var size = SIMD2<Float>(1, 1)
    /// En el iPad los estallidos crecen con la pantalla.
    private var unit: Float = 1
    private let palette: [SIMD3<Float>]
    private let gold = SIMD3<Float>(1.0, 0.62, 0.20)

    private let night: Float

    init?(view: MTKView, tint: UIColor, night: Float) {
        self.night = night
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        view.device = device
        view.colorPixelFormat = .bgra8Unorm
        func pipe(_ vertex: String, _ fragment: String, _ format: MTLPixelFormat, max: Bool = false) -> (any MTLRenderPipelineState)? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            let c = d.colorAttachments[0]!
            c.pixelFormat = format
            if max {
                // El máximo, no la suma: sumando, una estrella lenta se pintaría sobre sí misma hasta quemarse en blanco.
                c.isBlendingEnabled = true
                c.rgbBlendOperation = .max
                c.alphaBlendOperation = .max
            }
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let star = pipe("fwStarVertex", "fwStarFragment", .rgba16Float, max: true),
              let trail = pipe("fwScreenVertex", "fwTrailFragment", .rgba16Float),
              let blur = pipe("fwScreenVertex", "fwBlurFragment", .rgba16Float),
              let composite = pipe("fwScreenVertex", "fwCompositeFragment", view.colorPixelFormat) else { return nil }
        (starPipe, trailPipe, blurPipe, compositePipe) = (star, trail, blur, composite)
        self.queue = queue
        buffers = (0..<3).compactMap { _ in device.makeBuffer(length: MemoryLayout<GPUStar>.stride * Self.maxStars, options: .storageModeShared) }
        guard buffers.count == 3 else { return nil }

        // Los colores de los juegos son apagados a propósito; aquí, el mismo tono pero encendido, sus vecinos, su contrario y oro.
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        tint.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        func hue(_ shift: CGFloat, _ sat: CGFloat) -> SIMD3<Float> {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(hue: (h + shift + 1).truncatingRemainder(dividingBy: 1), saturation: sat, brightness: 1, alpha: 1).getRed(&r, green: &g, blue: &b, alpha: &a)
            return SIMD3(Float(r), Float(g), Float(b))
        }
        palette = [hue(0, 0.85), hue(0.09, 0.80), hue(0.5, 0.80), hue(-0.12, 0.80), SIMD3(1.0, 0.62, 0.20)]
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { trails = [] }

    // MARK: Dibujo

    private func makeTextures(_ view: MTKView) -> Bool {
        guard let device = view.device, view.bounds.width > 0 else { return false }
        size = SIMD2(Float(view.bounds.width), Float(view.bounds.height))
        unit = min(max(min(size.x, size.y) / 400, 0.85), 1.6)
        func texture(_ scale: CGFloat) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: max(1, Int(view.bounds.width * scale)),
                                                             height: max(1, Int(view.bounds.height * scale)), mipmapped: false)
            d.usage = [.renderTarget, .shaderRead]
            d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        // 2 px por punto bastan: es luz, y ahorra más de la mitad en un iPhone de 3×.
        let sharp = min(2, view.contentScaleFactor)
        trails = [texture(sharp), texture(sharp)].compactMap { $0 }
        glows = [texture(0.5), texture(0.5)].compactMap { $0 }
        guard trails.count == 2, glows.count == 2, let clear = queue.makeCommandBuffer() else { trails = []; return false }
        for t in trails { encode(clear, to: t, clear: true) { _ in } }
        clear.commit()
        return true
    }

    private func encode(_ buffer: any MTLCommandBuffer, to target: any MTLTexture, clear: Bool = false, _ body: (any MTLRenderCommandEncoder) -> Void) {
        let d = MTLRenderPassDescriptor()
        d.colorAttachments[0].texture = target
        d.colorAttachments[0].loadAction = clear ? .clear : .dontCare
        d.colorAttachments[0].storeAction = .store
        guard let e = buffer.makeRenderCommandEncoder(descriptor: d) else { return }
        body(e)
        e.endEncoding()
    }

    func draw(in view: MTKView) {
        guard !trails.isEmpty || makeTextures(view) else { return }
        let now = CACurrentMediaTime()
        let dt = Float(min(now - (lastTick ?? now), 1.0 / 30))
        lastTick = now
        time += dt
        if time > Self.length { view.isPaused = true; onEnd?(); return }
        step(dt)

        guard let drawable = view.currentDrawable, let commands = queue.makeCommandBuffer() else { return }
        frame += 1
        let store = buffers[frame % 3]
        let count = upload(to: store)
        // La estela pierde dos tercios de su luz cada 0,2 s; el velo entra rápido y se retira durante el sauce.
        let veil = night * ramp(0, 0.35) * (1 - ramp(4.6, 6.2))
        var u = GPUUniforms(size: size, fade: exp(-dt / 0.2), veil: veil)
        let (old, new) = (trails[(frame + 1) % 2], trails[frame % 2])

        encode(commands, to: new) { e in
            e.setRenderPipelineState(trailPipe)
            e.setFragmentTexture(old, index: 0)
            e.setFragmentBytes(&u, length: MemoryLayout<GPUUniforms>.stride, index: 1)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            guard count > 0 else { return }
            e.setRenderPipelineState(starPipe)
            e.setVertexBuffer(store, offset: 0, index: 0)
            e.setVertexBytes(&u, length: MemoryLayout<GPUUniforms>.stride, index: 1)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
        }
        for (source, target, way) in [(new, glows[0], SIMD2<Float>(4, 0)), (glows[0], glows[1], SIMD2(0, 1)),
                                      (glows[1], glows[0], SIMD2(2.4, 0)), (glows[0], glows[1], SIMD2(0, 2.4))] {
            var way = way
            encode(commands, to: target) { e in
                e.setRenderPipelineState(blurPipe)
                e.setFragmentTexture(source, index: 0)
                e.setFragmentBytes(&way, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
                e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            }
        }
        encode(commands, to: drawable.texture, clear: true) { e in
            e.setRenderPipelineState(compositePipe)
            e.setFragmentTexture(new, index: 0)
            e.setFragmentTexture(glows[1], index: 1)
            e.setFragmentBytes(&u, length: MemoryLayout<GPUUniforms>.stride, index: 1)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        commands.present(drawable)
        commands.commit()
    }

    private func ramp(_ from: Float, _ to: Float) -> Float {
        let t = min(max((time - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }

    private func upload(to buffer: any MTLBuffer) -> Int {
        let out = buffer.contents().bindMemory(to: GPUStar.self, capacity: Self.maxStars)
        var n = 0
        func put(_ from: SIMD2<Float>, _ to: SIMD2<Float>, _ color: SIMD3<Float>, _ radius: Float) {
            guard n < Self.maxStars else { return }
            out[n] = GPUStar(from: from, to: to, color: SIMD4(color, 1), radius: radius)
            n += 1
        }
        for r in rockets { put(r.last, r.position, gold * 1.6, 2.6 * unit) }
        for s in stars {
            let f = s.age / s.life
            if s.isFlash { put(s.position, s.position, s.color * (1 - f) * (1 - f) * s.bright, s.radius); continue }
            // Nace casi blanca, toma su color y vira al final; se apaga en el último 40 %.
            let heat = max(0, 1 - s.age / 0.22)
            var c = s.color + (s.endColor - s.color) * min(1, max(0, (f - 0.35) / 0.4))
            c = c * 1.5 + SIMD3(repeating: 2.2) * heat * heat
            var light = s.bright * min(1, (1 - f) / 0.4)
            if s.tail == .twinkle, f > 0.45 { light *= Float.random(in: 0..<1) < 0.3 ? 2.4 : 0.12 }
            put(s.last, s.position, c * light, s.radius * (1 - 0.35 * f))
        }
        return n
    }

    // MARK: Simulación

    private func step(_ dt: Float) {
        while launched < Self.program.count, time >= Self.program[launched].time {
            launch(Self.program[launched])
            launched += 1
        }
        var born: [Star] = []
        for i in rockets.indices {
            rockets[i].last = rockets[i].position
            rockets[i].velocity.y += Self.gravity * 2.2 * dt
            rockets[i].position += rockets[i].velocity * dt
            rockets[i].fuse -= dt
            born.append(ember(at: rockets[i].position, gold, life: 0.4))
            if rockets[i].fuse <= 0 { burst(rockets[i].shell, at: rockets[i].position, into: &born) }
        }
        rockets.removeAll { $0.fuse <= 0 }

        for i in stars.indices {
            stars[i].last = stars[i].position
            stars[i].age += dt
            stars[i].velocity.y += Self.gravity * stars[i].gravity * dt
            stars[i].velocity *= exp(-stars[i].drag * dt)
            stars[i].position += stars[i].velocity * dt
            let s = stars[i]
            switch s.tail {
            case .split where s.age > s.life * 0.45:
                // Cada estrella se abre en cruz.
                let turn = Float.random(in: 0..<(.pi / 2))
                for k in 0..<4 {
                    let a = turn + Float(k) * .pi / 2
                    born.append(star(s.position, SIMD2(cos(a), sin(a)) * 105 * unit + s.velocity * 0.4, s.color, to: s.endColor,
                                     radius: 2.2, life: Float.random(in: 0.7...0.9), drag: 2.6, gravity: 0.4))
                }
                stars[i].age = s.life
            case .embers where Float.random(in: 0..<1) < 14 * dt && s.age < s.life * 0.8:
                born.append(ember(at: s.position, s.endColor, life: 0.8))
            default: break
            }
        }
        let floor = size.y + 40
        stars.removeAll { $0.age >= $0.life || $0.position.y > floor }
        stars.append(contentsOf: born.prefix(max(0, Self.maxStars - 40 - stars.count)))
    }

    private func launch(_ shell: Shell) {
        // Sale de abajo, algo hacia el centro, y la mecha dura lo justo para llegar casi parado a su altura.
        let goal = SIMD2(size.x * (shell.x + .random(in: -0.03...0.03)), size.y * (shell.y + .random(in: -0.02...0.02)))
        let start = SIMD2(goal.x + (size.x / 2 - goal.x) * 0.35, size.y + 10)
        let t = Float.random(in: 0.6...0.72), g = Self.gravity * 2.2
        let v = SIMD2((goal.x - start.x) / t, (goal.y - start.y) / t - g * t / 2)
        rockets.append(Rocket(position: start, velocity: v, last: start, fuse: t, shell: shell))
    }

    private func star(_ at: SIMD2<Float>, _ velocity: SIMD2<Float>, _ color: SIMD3<Float>, to end: SIMD3<Float>, radius: Float, life: Float,
                      drag: Float, gravity: Float, bright: Float = 1, tail: Star.Tail = .none) -> Star {
        Star(position: at, velocity: velocity, last: at, color: color, endColor: end, radius: radius * unit, life: life,
             drag: drag, gravity: gravity, bright: bright, tail: tail)
    }

    private func ember(at p: SIMD2<Float>, _ color: SIMD3<Float>, life: Float) -> Star {
        star(p, SIMD2(.random(in: -14...14), .random(in: -8...16)), color, to: color, radius: 1.5, life: life * Float.random(in: 0.6...1.1),
             drag: 2, gravity: 0.35, bright: 0.5)
    }

    /// Dirección al azar en una ESFERA vista de frente (con algo de perspectiva): en un círculo plano quedaba un aro.
    private func ball() -> (way: SIMD2<Float>, near: Float) {
        let z = Float.random(in: -1...1), a = Float.random(in: 0..<(2 * .pi)), r = (1 - z * z).squareRoot()
        return (SIMD2(cos(a), sin(a)) * r * (1 + 0.18 * z), 0.8 + 0.25 * z)
    }

    private func burst(_ shell: Shell, at c: SIMD2<Float>, into out: inout [Star]) {
        let color = palette[shell.color], other = palette[(shell.color + 1) % palette.count]
        let v = 400 * shell.size * unit
        // Fogonazo: ilumina el cielo alrededor.
        var flash = star(c, .zero, SIMD3(repeating: 0.55) + color * 0.6, to: color, radius: 120 * shell.size, life: 0.28, drag: 0, gravity: 0)
        flash.isFlash = true
        out.append(flash)

        switch shell.kind {
        case .peony:
            for _ in 0..<Int(150 * shell.size) {
                let b = ball()
                out.append(star(c, b.way * v * Float.random(in: 0.93...1.04), color, to: other, radius: 2.7, life: .random(in: 1.25...1.7),
                                drag: 2.9, gravity: 0.42, bright: b.near))
            }
            // Corazón de otro color.
            for _ in 0..<45 { out.append(star(c, ball().way * v * 0.4, other, to: other, radius: 2.3, life: .random(in: 0.8...1.1), drag: 2.9, gravity: 0.4)) }
        case .saturn:
            for _ in 0..<80 { out.append(star(c, ball().way * v * 0.55, color, to: color, radius: 2.5, life: .random(in: 1.0...1.3), drag: 2.9, gravity: 0.4)) }
            let turn = Float.random(in: -0.6...0.6), tilt = Float.random(in: 0.28...0.42)
            for k in 0..<64 {
                let a = Float(k) / 64 * 2 * .pi, p = SIMD2(cos(a), sin(a) * tilt)
                let d = SIMD2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn))
                out.append(star(c, d * v * 1.15, other, to: other, radius: 2.5, life: 1.35, drag: 2.9, gravity: 0.4))
            }
        case .crackle:
            for _ in 0..<130 {
                out.append(star(c, ball().way * v * Float.random(in: 0.5...1), color, to: SIMD3(1, 0.95, 0.85), radius: 2.4, life: .random(in: 1.3...1.9),
                                drag: 2.7, gravity: 0.4, tail: .twinkle))
            }
        case .crossette:
            for _ in 0..<26 {
                out.append(star(c, ball().way * v * Float.random(in: 0.85...1), color, to: other, radius: 3, life: 1.05, drag: 2.3, gravity: 0.35, tail: .split))
            }
        case .palm:
            for k in 0..<18 {
                let a = Float(k) / 18 * 2 * .pi + .random(in: -0.1...0.1)
                out.append(star(c, SIMD2(cos(a), sin(a) * 0.9 - 0.2) * v * Float.random(in: 0.8...1), gold, to: gold, radius: 4.2,
                                life: .random(in: 1.6...2), drag: 1.9, gravity: 0.9, tail: .embers))
            }
        case .willow:
            for _ in 0..<150 {
                let b = ball()
                out.append(star(c, b.way * v * Float.random(in: 0.55...1), gold, to: SIMD3(1, 0.42, 0.10), radius: 2.5, life: .random(in: 2.0...2.8),
                                drag: 2.3, gravity: 0.75, bright: b.near, tail: Bool.random() ? .embers : .twinkle))
            }
        }
    }
}
#endif
