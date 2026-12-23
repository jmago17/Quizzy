//
//  WatchEchoView.swift — Quizzy Watch
//  Eco (2026-12-22, pedido por Josu como «el Simón»): cuatro teclas de color se encienden en una secuencia que
//  crece de una en una; hay que repetirla. Un fallo y se acaba. Puntos = rondas completadas. Nombre propio
//  porque «Simon» es marca registrada.
//  Se juega tocando, no con la Corona: cada tecla ocupa un cuarto de pantalla y tiene color, símbolo (para no
//  depender del color), nota y toque propios.
//  Desde el 2026-12-23 también en el iPhone (`EchoGame.swift`), con el mismo motor y las mismas reglas.
//  Bucle y pantallas: `WatchArcadeStage`. El motor (`EchoWorld`) no toca WatchKit: avisa con `onTone`.
//

import SwiftUI

enum WatchEcho {
    static var info: ArcadeInfo {
        ArcadeInfo(id: "echo", title: AppLanguage.text("Eco", "Echo"),
                   hint: AppLanguage.text("Mira y repite", "Watch and repeat"), color: Color(hex: 0x5FD0B0),
                   symbol: "hand.tap.fill")
    }
    static let backdrop = Color(hex: 0x0D1018)
    static let colors = [Color(hex: 0x3CCB8C), Color(hex: 0xF2645A), Color(hex: 0xF5BE3D), Color(hex: 0x4FA8F0)]
    static let symbols = ["triangle.fill", "circle.fill", "square.fill", "diamond.fill"]

    /// Las cuatro teclas (0 y 1 arriba, 2 y 3 abajo) dentro de `board`. `outer` = radio de las esquinas de fuera.
    static func tiles(in board: CGRect, gap: CGFloat, outer: CGFloat, inner: CGFloat) -> [(rect: CGRect, path: Path)] {
        let w = (board.width - gap) / 2, h = (board.height - gap) / 2
        return (0..<4).map { i in
            let right = i % 2 == 1, low = i >= 2
            let rect = CGRect(x: board.minX + (right ? w + gap : 0), y: board.minY + (low ? h + gap : 0), width: w, height: h)
            let radii = RectangleCornerRadii(topLeading: !right && !low ? outer : inner, bottomLeading: !right && low ? outer : inner,
                                             bottomTrailing: right && low ? outer : inner, topTrailing: right && !low ? outer : inner)
            return (rect, UnevenRoundedRectangle(cornerRadii: radii, style: .continuous).path(in: rect))
        }
    }

    static func drawIcon(in ctx: inout GraphicsContext, size: CGSize) {
        let side = min(size.width, size.height) - 2
        let board = CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
        for (i, tile) in tiles(in: board, gap: 2, outer: side * 0.32, inner: 2).enumerated() { ctx.fill(tile.path, with: .color(colors[i])) }
    }
}

final class EchoWorld: ArcadeWorld {
    static var usesPress: Bool { true }
    static var crownHaptics: Bool { false }
    /// Segundos sin tocar antes de darlo por fallado; los últimos `warnTime` se ven vaciarse en el centro.
    static let patience: CGFloat = 8, warnTime: CGFloat = 4

    enum Phase: Equatable { case pause, show, listen, fail }

    /// Suena y vibra la tecla `0…3`; `-1` = fallo.
    var onTone: (Int) -> Void = { _ in }

    /// iPhone: sitio del tablero dentro del lienzo. `nil` (reloj) = toda la pantalla bajo la hora.
    var frame: CGRect?

    private(set) var phase = Phase.pause
    private(set) var sequence: [Int] = []
    private(set) var position = 0          // la que toca enseñar o repetir
    private(set) var lit: Int?
    private(set) var score = 0
    private var size: CGSize = .zero
    private var t: CGFloat = 0             // tiempo en la fase actual (o desde el último toque)
    private var glow = [CGFloat](repeating: 0, count: 4)
    private var pressed = false
    private var queued = ArcadeEvent.none
    private var over = false
    private var demoWait: CGFloat = 0

    func reset(size: CGSize) {
        self.size = size
        phase = .pause; sequence = []; position = 0; lit = nil; score = 0; t = 0
        glow = [0, 0, 0, 0]; pressed = false; queued = .none; over = false; demoWait = 0
    }
    func resize(_ size: CGSize) { self.size = size }

    /// Cada ronda va algo más rápida, con un suelo para que los toques de la muñeca no se pisen.
    static func onTime(round: Int) -> CGFloat { max(0.22, 0.48 - 0.018 * CGFloat(round)) }
    static func gapTime(round: Int) -> CGFloat { max(0.10, 0.20 - 0.008 * CGFloat(round)) }

    private var board: CGRect {
        frame ?? CGRect(x: 4, y: ArcadeHUD.top + 6, width: size.width - 8, height: size.height - ArcadeHUD.top - 10)
    }

    /// Tecla bajo el dedo; por encima del tablero (salir, marcador, hora), ninguna.
    func tile(at p: CGPoint) -> Int? {
        guard p.y >= board.minY - 2, frame.map({ $0.insetBy(dx: -8, dy: -8).contains(p) }) ?? true else { return nil }
        return (p.x < board.midX ? 0 : 1) + (p.y < board.midY ? 0 : 2)
    }

    private func grow() {
        var next = Int.random(in: 0..<4)
        // Nunca tres iguales seguidas: cuesta contarlas y no es memoria.
        if sequence.count >= 2, sequence.suffix(2).allSatisfy({ $0 == next }) { next = (next + Int.random(in: 1...3)) % 4 }
        sequence.append(next)
    }

    func press(_ down: Bool, at point: CGPoint) {
        guard down else {
            pressed = false
            if phase == .listen || phase == .pause { lit = nil }
            return
        }
        guard phase == .listen, !over, let i = tile(at: point) else { return }
        pressed = true
        t = 0
        guard i == sequence[position] else { return fail() }
        light(i)
        position += 1
        if position == sequence.count {
            score = sequence.count
            if score % 5 == 0 { queued = .success }
            phase = .pause
        }
    }

    private func light(_ i: Int) { lit = i; glow[i] = 1; onTone(i) }

    private func fail() {
        phase = .fail; t = 0; lit = nil
        queued = .hit
        onTone(-1)
    }

    func step(dt: CGFloat, input: CGFloat) -> ArcadeEvent {
        guard size.width > 0, !over else { return .none }
        t += dt
        for i in 0..<4 { glow[i] = lit == i ? 1 : max(0, glow[i] - dt * 6) }
        let event = queued
        queued = .none
        switch phase {
        case .pause:
            // Un respiro entre rondas; la primera espera un poco más.
            if t >= (sequence.isEmpty ? 0.7 : 0.9) {
                grow()
                phase = .show; position = 0; t = 0
                light(sequence[0])
            }
        case .show:
            let on = Self.onTime(round: sequence.count)
            if t >= on { lit = nil }
            if t >= on + Self.gapTime(round: sequence.count) {
                t = 0; position += 1
                if position < sequence.count { light(sequence[position]) } else { phase = .listen; position = 0 }
            }
        case .listen:
            if t >= Self.patience { fail(); return .none }
        case .fail:
            // Parpadea la que tocaba.
            let right = sequence[position]
            glow[right] = Int(t / 0.18) % 2 == 0 ? 1 : 0.15
            if t >= 1.3 { over = true; return .dead }
        }
        return event
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(WatchEcho.backdrop))
        let tiles = WatchEcho.tiles(in: board, gap: 5, outer: (frame?.width ?? min(size.width, size.height)) * 0.2, inner: 12)
        for (i, tile) in tiles.enumerated() {
            let g = Double(glow[i]), color = WatchEcho.colors[i]
            if g > 0.05 {
                ctx.drawLayer { layer in
                    layer.addFilter(.blur(radius: 9))
                    layer.fill(tile.path, with: .color(color.opacity(0.7 * g)))
                }
            }
            ctx.fill(tile.path, with: .color(WatchEcho.backdrop))
            ctx.fill(tile.path, with: .linearGradient(Gradient(colors: [color.opacity(0.42 + 0.58 * g), color.opacity(0.26 + 0.70 * g)]),
                                                      startPoint: CGPoint(x: tile.rect.midX, y: tile.rect.minY),
                                                      endPoint: CGPoint(x: tile.rect.midX, y: tile.rect.maxY)))
            ctx.fill(tile.path, with: .color(.white.opacity(0.28 * g)))
            ctx.stroke(tile.path, with: .linearGradient(Gradient(colors: [.white.opacity(0.28 + 0.4 * g), .clear]),
                                                        startPoint: CGPoint(x: tile.rect.midX, y: tile.rect.minY),
                                                        endPoint: CGPoint(x: tile.rect.midX, y: tile.rect.midY)), lineWidth: 1)
            // El símbolo, hacia la esquina de fuera: el centro lo tapa el disco.
            let dx: CGFloat = i % 2 == 0 ? -5 : 5, dy: CGFloat = i < 2 ? -5 : 5
            ctx.draw(Text(Image(systemName: WatchEcho.symbols[i])).font(.system(size: 19, weight: .bold)).foregroundColor(.white.opacity(0.5 + 0.5 * g)),
                     at: CGPoint(x: tile.rect.midX + dx, y: tile.rect.midY + dy))
        }
        drawHub(in: &ctx, center: CGPoint(x: board.midX, y: board.midY), radius: (frame?.width ?? size.width) * 0.135)
    }

    /// Disco central: ojo = mira; mano = te toca, con el aro que avanza; al agotarse el tiempo, se vacía en coral.
    private func drawHub(in ctx: inout GraphicsContext, center c: CGPoint, radius r: CGFloat) {
        func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
        ctx.fill(circle(r + 4), with: .color(WatchEcho.backdrop))
        ctx.fill(circle(r), with: .color(Color(hex: 0x242C40)))
        let left = Self.patience - t, hurry = phase == .listen && left < Self.warnTime
        let share: CGFloat = switch phase {
        case .listen: hurry ? max(0, left / Self.warnTime) : CGFloat(position) / CGFloat(max(1, sequence.count))
        case .pause: score > 0 ? 1 : 0
        case .show, .fail: 0
        }
        if share > 0 {
            var ring = Path()
            ring.addArc(center: c, radius: r - 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * Double(share)), clockwise: false)
            ctx.stroke(ring, with: .color(hurry ? WatchEcho.colors[1] : .white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        let symbol = switch phase {
        case .pause: score > 0 ? "checkmark" : "eye.fill"
        case .show: "eye.fill"
        case .listen: "hand.tap.fill"
        case .fail: "xmark"
        }
        ctx.draw(Text(Image(systemName: symbol)).font(.system(size: r * 0.72, weight: .bold))
            .foregroundColor(phase == .fail ? WatchEcho.colors[1] : .white), at: c)
    }

    /// El piloto repite bien hasta la ronda 7 y ahí falla (para capturar el final). Pulsa cada 0,3 s.
    func autopilot() -> CGFloat {
        guard phase == .listen, !sequence.isEmpty else { return 0.5 }
        if pressed, t > 0.14 { press(false, at: .zero) }
        guard !pressed, t > 0.3 else { return 0.5 }
        let want = sequence.count == 7 && position == 3 ? (sequence[position] + 1) % 4 : sequence[position]
        press(true, at: CGPoint(x: want % 2 == 0 ? board.minX + 10 : board.maxX - 10, y: want < 2 ? board.minY + 10 : board.maxY - 10))
        return 0.5
    }
}

#if os(iOS) || os(watchOS)
import AVFoundation
#if os(watchOS)
import WatchKit
#endif

/// Notas de las teclas, sintetizadas (sin ficheros). En silencio no suenan; los toques, sí.
@MainActor
final class EchoSound {
    private var players: [AVAudioPlayer] = []

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        // Do, mi, sol, do: agudas, que es lo que da el altavoz del reloj. La última, grave, es el fallo.
        players = [523.25, 659.25, 783.99, 1046.5, 196].compactMap { hz in
            let player = try? AVAudioPlayer(data: Self.wav(hz: hz, seconds: hz < 300 ? 0.6 : 0.32))
            player?.prepareToPlay()
            return player
        }
    }

    func play(_ tone: Int) {
        #if os(watchOS)
        let types: [WKHapticType] = [.click, .directionUp, .directionDown, .start]
        if types.indices.contains(tone) { WKInterfaceDevice.current().play(types[tone]) }
        #else
        if tone >= 0 { PZHaptics.tick() }
        #endif
        guard players.count == 5 else { return }
        let player = players[tone < 0 ? 4 : tone]
        player.currentTime = 0
        player.play()
    }

    /// WAV mono de 16 bits: la nota con un poco de su octava y caída suave.
    private static func wav(hz: Double, seconds: Double) -> Data {
        let rate = 22_050, count = Int(Double(rate) * seconds)
        var data = Data()
        func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { data.append(contentsOf: $0) } }
        func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); u32(36 + count * 2)
        data.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
        data.append(contentsOf: Array("data".utf8)); u32(count * 2)
        for i in 0..<count {
            let time = Double(i) / Double(rate), phase = 2 * Double.pi * hz * time
            let envelope = min(1, time / 0.008) * min(1, (seconds - time) / 0.05) * exp(-time * 3)
            let sample = (sin(phase) + 0.35 * sin(2 * phase)) / 1.35 * envelope
            withUnsafeBytes(of: Int16(sample * 28_000).littleEndian) { data.append(contentsOf: $0) }
        }
        return data
    }
}
#endif

#if os(watchOS)
struct WatchEchoView: View {
    @State private var world = EchoWorld()
    @State private var sound: EchoSound?
    var body: some View {
        WatchArcadeStage(info: WatchEcho.info, world: world)
            .onAppear {
                guard sound == nil else { return }
                let sound = EchoSound()
                self.sound = sound
                world.onTone = { tone in MainActor.assumeIsolated { sound.play(tone) } }
            }
    }
}
#endif
