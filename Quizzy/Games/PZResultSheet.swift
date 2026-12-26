#if os(iOS)
//
//  PZResultSheet.swift — News Raider
//  Shared end-of-game sheet. Replaces the generic .alert in all five games.
//

import SwiftUI

extension Notification.Name {
    static let pzOpenNextGame = Notification.Name("newsraider.puzzles.openNextGame")
    static let pzNewSameGame = Notification.Name("newsraider.puzzles.newSameGame")
}

/// Acción de navegación pedida desde una hoja de resultado. Se lanza cuando la hoja
/// YA se ha cerrado (onDisappear), no tras un retraso fijo: cambiar la ruta del hub
/// mientras la hoja aún se está descartando hace que la navegación se pierda o
/// deje una pantalla vacía, y el tiempo de cierre varía según el dispositivo.
@MainActor enum PZPendingNav {
    private static var pending: (name: Notification.Name, raw: String)?
    static func request(_ name: Notification.Name, _ raw: String) {
        pending = (name, raw)
        // Red de seguridad: si onDisappear no llegara, la acción se ejecuta igualmente.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            flush()
        }
    }
    /// Hay una navegación pedida y aún sin lanzar (para no pedir la valoración encima de un cambio de juego).
    static var hasPending: Bool { pending != nil }
    static func flush() {
        guard let p = pending else { return }
        pending = nil
        NotificationCenter.default.post(name: p.name, object: p.raw)
    }
}

struct PZResult: Identifiable {
    let id = UUID()
    let kind: PuzzleKind
    let didWin: Bool
    let headline: String
    let detail: String?
    let metrics: [(label: String, value: String)]
    let shareText: String
}

struct PZResultSheet: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let result: PZResult
    var onNext: ((PuzzleKind) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var choosingSize = false
    /// Dispara la onda expansiva (shader `pzShockwave`) una vez al aparecer, si se ha ganado.
    @State private var wave = 0

    private var next: PuzzleKind? {
        PuzzleProgress.shared.nextPending(after: result.kind)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: PZSpace.lg) {
                badge
                VStack(spacing: PZSpace.sm) {
                    Text(result.headline)
                        .font(PZFont.display)
                        .foregroundStyle(PZColor.ink)
                        .multilineTextAlignment(.center)
                    if let d = result.detail {
                        Text(d)
                            .font(PZFont.body)
                            .foregroundStyle(PZColor.inkSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                if !result.metrics.isEmpty { metricsRow }
                actions
            }
            .padding(.horizontal, PZSpace.xl)
            .padding(.top, PZSpace.lg)
            .padding(.bottom, PZSpace.xxl)
            .keyframeAnimator(initialValue: 0.0, trigger: wave) { content, t in
                let badgeY = PZSpace.lg + 44
                content.visualEffect { c, proxy in
                    c.layerEffect(ShaderLibrary.pzShockwave(.float2(proxy.size.width / 2, badgeY), .float(t),
                                                            .float(650), .float(12)),
                                  maxSampleOffset: CGSize(width: 16, height: 16),
                                  isEnabled: t > 0.001 && t < 1.15)
                }
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(1.2, duration: 1.2)
            }
        }
        .onDisappear {
            PZFireworks.finish()
            ReviewPrompt.resultClosed(game: result.kind.rawValue, didWin: result.didWin, navigating: PZPendingNav.hasPending)
            PZPendingNav.flush()
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(PZRadius.sheet)
        .presentationDragIndicator(.visible)
        .presentationBackground { LiquidCanvasBackground() }
        .onAppear {
            appeared = true
            guard result.didWin else { return }
            PZHaptics.win()
            guard !reduceMotion else { return }
            PZFireworks.launch(tint: UIColor(PZ.color(result.kind)))
            wave += 1
        }
    }

    @ViewBuilder private var badge: some View {
        Group {
            if result.didWin {
                // Medalla con volumen y brillo metálico (shader `pzShine`) que barre cada 2,4 s.
                TimelineView(.animation(paused: reduceMotion)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
                    Image(systemName: result.kind.symbol)
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
                        .frame(width: 88, height: 88)
                        .pzVolume(PZ.color(result.kind), glow: true, circle: true)
                        .compositingGroup()
                        .colorEffect(ShaderLibrary.pzShine(.float2(88, 88), .float(t), .float(2.4)),
                                     isEnabled: !reduceMotion)
                }
            } else {
                PZWashBadge(color: PZColor.inkSecondary, size: 88) {
                    Image(systemName: "clock.badge.xmark")
                        .font(.system(size: 38, weight: .bold))
                }
            }
        }
        .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
        .animation(reduceMotion ? nil : .bouncy(duration: 0.55), value: appeared)
        .accessibilityHidden(true)
    }

    private var metricsRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(result.metrics.enumerated()), id: \.offset) { i, m in
                if i > 0 {
                    Rectangle().fill(PZColor.hairline).frame(width: 1, height: 34)
                }
                VStack(spacing: PZSpace.xxs) {
                    Text(m.value)
                        .font(PZFont.metric)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(m.label).pzLabelStyle()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, PZSpace.md)
        .background(PZColor.fill, in: PZRadius.rect(PZRadius.card))
    }

    private var actions: some View {
        VStack(spacing: PZSpace.sm) {
            ShareLink(item: result.shareText) {
                Label(AppLanguage.text("Compartir resultado", "Share result"), systemImage: "square.and.arrow.up")
                    .pzPill(PZ.color(result.kind), wide: true)
            }
            .buttonStyle(.plain)

            if result.kind == .wordsearch {
                // Un `Menu` no sabe dibujar la pastilla (sale un cuadro amarillo): botón y lista aparte.
                Button { PZFireworks.finish(); choosingSize = true } label: { another(AppLanguage.text("Jugar otra sopa", "Play another word search")) }
                    .buttonStyle(.plain)
                    .confirmationDialog(AppLanguage.text("Tamaño", "Size"), isPresented: $choosingSize, titleVisibility: .visible) {
                        WordSearchSizeButtons {
                            PZPendingNav.request(.pzNewWordSearch, $0.rawValue)
                            dismiss()
                        }
                    }
            } else {
                Button {
                    PZPendingNav.request(.pzNewSameGame, result.kind.rawValue)
                    dismiss()
                } label: { another(AppLanguage.text("Jugar otro \(result.kind.title)", "Play another \(result.kind.title)")) }
                .buttonStyle(.plain)
            }

            if let next {
                Button {
                    if let onNext {
                        dismiss()
                        onNext(next)
                    } else {
                        // Result sheets live inside each game, while the hub owns
                        // the navigation destination. The hub is asked to replace the
                        // current game once this sheet has finished dismissing.
                        PZPendingNav.request(.pzOpenNextGame, next.rawValue)
                        dismiss()
                    }
                } label: {
                    Label(AppLanguage.text("Siguiente: \(next.title)", "Next: \(next.title)"), systemImage: "arrow.right")
                        .pzPill(PZColor.ink, wide: true)
                }
                .buttonStyle(.plain)
            }

        }
    }

    private func another(_ title: String) -> some View {
        Label(title, systemImage: FreeTier.unlocked ? "arrow.clockwise" : "lock.fill")
            .pzPill(PZ.color(result.kind), wide: true)
    }
}
#endif
