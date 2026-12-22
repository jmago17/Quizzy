#if os(iOS)
//
//  MurdokuCaseUI.swift — Quizzy
//  Tema y piezas sin estado de la pantalla de Murdoku (fase 2, rediseño).
//  La mecánica sigue en `MurdokuGame` (MurdleGame.swift); aquí solo hay
//  colores, medidas y vistas que reciben valores.
//

import SwiftUI

extension Notification.Name {
    /// «Otro caso» con nivel (`object` = `MurdokuPuzzle.Level.rawValue`).
    static let pzNewMurdoku = Notification.Name("kuizzy.murdoku.new")
}

/// Único sitio para ajustar colores y medidas de Murdoku. La pantalla usa
/// siempre esta paleta oscura, sea cual sea la apariencia del sistema.
enum MurdokuTheme {
    private static func hex(_ value: String) -> Color { Color(uiColor: UIColor(hex: value)) }

    // Superficies
    static let background = hex("12151F")
    static let card = hex("1B2233")
    static let cardBorder = hex("2C3650")
    static let hairline = hex("2A3247")
    static let controlTrack = hex("1E2433")
    static let controlOn = hex("4B5265")
    static let disabledFill = hex("2A3040")

    // Texto
    static let text = hex("F4F6FB")
    static let textMuted = hex("8E97AB")
    static let onAccent = hex("10141D")

    // Acentos
    static let accent = hex("8FC2F2")
    static let coral = hex("F0766B")
    static let mark = hex("E0738C")
    static let badge = hex("5FD0B0")

    // Tablero
    static let boardGap = hex("1F2634")
    static let boardBorder = hex("B9C3D6")
    static let roomDivider = hex("AEBBD2")
    static let roomLabelFill = hex("1A1F2B")
    static let roomLabelText = hex("B4BED1")
    static let furnitureTint = hex("A9B8D0")
    static let furnitureLift = Color.white.opacity(0.13)
    static let focusLine = hex("C9DBF5")
    static let avatarPaper = hex("F4EEE2")
    /// Objetos del Difícil: un solo color (marfil), para no confundirlos con los de los sospechosos.
    static let item = hex("E9D9B0")
    static let rooms = ["3F5A4C", "3F5068", "4B4265", "5C5040", "5E4150"].map(hex)
    static let suspects = ["F2B95C", "5FD0B0", "8DB7F5", "B3A1F7", "F2798B"].map(hex)

    // Medidas
    static let twoColumnMinWidth: CGFloat = 900
    static let leftColumnFraction: CGFloat = 0.47
    static let columnGap: CGFloat = 56
    static let screenPadding: CGFloat = 16
    static let screenPaddingWide: CGFloat = 36
    static let sectionGap: CGFloat = 20
    static let controlGap: CGFloat = 12
    /// Alto que se reserva bajo el tablero (segmentado, fichas, botón, ayuda)
    /// para que en horizontal quepa todo sin desplazarse.
    static let controlsReserve: CGFloat = 300
    /// Difícil: la fila de objetos y su separación.
    static let itemRowHeight: CGFloat = 56
    static let boardMaxSide: CGFloat = 560
    static let boardRadius: CGFloat = 14
    static let boardBorderWidth: CGFloat = 3
    static let cellGap: CGFloat = 2
    static let cellRadius: CGFloat = 2
    static let roomDividerWidth: CGFloat = 1.5
    static let cardRadius: CGFloat = 22
    static let cardPadding: CGFloat = 18
    static let chipRadius: CGFloat = 14
    static let minTarget: CGFloat = 44
    static let checkButtonHeight: CGFloat = 56
    static let stampAngle: Double = -5
}

/// Tarjeta oscura con borde fino.
struct MurdokuCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: MurdokuTheme.cardRadius, style: .continuous)
        content
            .padding(MurdokuTheme.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MurdokuTheme.card, in: shape)
            .overlay { shape.strokeBorder(MurdokuTheme.cardBorder, lineWidth: 1) }
    }
}

/// El retrato que ya tenía el juego, dentro de un cuadrado redondeado con
/// el borde del color del sospechoso.
struct MurdokuAvatarTile: View {
    let index: Int
    let color: Color
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        MurdokuCharacterPortrait(index: index, framed: false)
            .environment(\.colorScheme, .light)
            .scaleEffect(size / 44 * 0.9)
            .frame(width: size, height: size)
            .background(MurdokuTheme.avatarPaper)
            .clipShape(shape)
            .overlay { shape.strokeBorder(color, lineWidth: max(1.5, size * 0.065)) }
            .accessibilityHidden(true)
    }
}

/// Dibujo de cada clase de objeto (Difícil), en el mismo trazo que los muebles.
struct MurdokuItemIcon: View {
    let kind: MurdlePuzzle.WeaponKind
    var tint: Color = MurdokuTheme.onAccent

    var body: some View {
        GeometryReader { geo in
            path(w: geo.size.width, h: geo.size.height)
                .stroke(tint, style: StrokeStyle(lineWidth: max(1, geo.size.width * 0.09), lineCap: .round, lineJoin: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func path(w: CGFloat, h: CGFloat) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }
        var p = Path()
        switch kind {
        case .firearm:   // pistola: cañón, culata y gatillo
            p.addLines([pt(0.08, 0.26), pt(0.92, 0.26), pt(0.92, 0.46), pt(0.46, 0.46), pt(0.36, 0.84), pt(0.12, 0.84), pt(0.20, 0.46), pt(0.08, 0.46)])
            p.closeSubpath()
            p.move(to: pt(0.62, 0.46)); p.addQuadCurve(to: pt(0.42, 0.64), control: pt(0.62, 0.64))
        case .blade:     // hoja en diagonal, guarda y mango
            p.addLines([pt(0.88, 0.10), pt(0.80, 0.44), pt(0.46, 0.70), pt(0.32, 0.56), pt(0.62, 0.22)])
            p.closeSubpath()
            p.move(to: pt(0.24, 0.50)); p.addLine(to: pt(0.52, 0.78))
            p.move(to: pt(0.36, 0.66)); p.addLine(to: pt(0.12, 0.90))
        case .poison:    // frasco con tapón y nivel
            p.addRect(CGRect(x: w * 0.38, y: h * 0.08, width: w * 0.24, height: h * 0.12))
            p.move(to: pt(0.42, 0.20)); p.addLine(to: pt(0.42, 0.38))
            p.addQuadCurve(to: pt(0.20, 0.68), control: pt(0.20, 0.44))
            p.addQuadCurve(to: pt(0.36, 0.92), control: pt(0.20, 0.92))
            p.addLine(to: pt(0.64, 0.92))
            p.addQuadCurve(to: pt(0.80, 0.68), control: pt(0.80, 0.92))
            p.addQuadCurve(to: pt(0.58, 0.38), control: pt(0.80, 0.44))
            p.addLine(to: pt(0.58, 0.20))
            p.move(to: pt(0.22, 0.64)); p.addLine(to: pt(0.78, 0.64))
        case .ligature:  // cuerda: lazo con dos cabos
            p.addEllipse(in: CGRect(x: w * 0.20, y: h * 0.08, width: w * 0.60, height: h * 0.50))
            p.move(to: pt(0.42, 0.57)); p.addQuadCurve(to: pt(0.72, 0.92), control: pt(0.46, 0.80))
            p.move(to: pt(0.58, 0.57)); p.addQuadCurve(to: pt(0.28, 0.92), control: pt(0.54, 0.80))
        case .blunt:     // maza: cabeza y mango
            p.addRoundedRect(in: CGRect(x: w * 0.16, y: h * 0.12, width: w * 0.68, height: h * 0.30),
                             cornerSize: CGSize(width: w * 0.08, height: w * 0.08))
            p.move(to: pt(0.50, 0.42)); p.addLine(to: pt(0.50, 0.90))
        }
        return p
    }
}

/// Ficha de objeto en el tablero: marfil, con el dibujo oscuro.
struct MurdokuItemTile: View {
    let kind: MurdlePuzzle.WeaponKind
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        MurdokuItemIcon(kind: kind)
            .padding(size * 0.17)
            .frame(width: size, height: size)
            .background(MurdokuTheme.item, in: shape)
            .overlay { shape.strokeBorder(MurdokuTheme.onAccent.opacity(0.55), lineWidth: max(1, size * 0.04)) }
            .accessibilityHidden(true)
    }
}

/// Menú «…» de la partida. Aparte y `Equatable` a propósito: dentro de `MurdokuGame` el segundero lo
/// rehacía cada segundo y, con el menú abierto, a veces se perdía el toque (medido, 2026-12-22).
struct MurdokuMoreMenu: View, Equatable {
    let english: Bool
    let erasing: Bool
    let toggleErase: () -> Void

    nonisolated static func == (a: Self, b: Self) -> Bool { a.english == b.english && a.erasing == b.erasing }
    private func t(_ es: String, _ en: String) -> String { english ? en : es }

    var body: some View {
        Menu {
            Section(t("Otro caso", "Another case")) {
                ForEach(MurdokuPuzzle.Level.allCases, id: \.self) { level in
                    Button(level.menuTitle, systemImage: FreeTier.unlocked ? "sparkles" : "lock.fill") {
                        NotificationCenter.default.post(name: .pzNewMurdoku, object: level.rawValue)
                    }
                }
            }
            Button(erasing ? t("Dejar de borrar", "Stop erasing") : t("Borrar una casilla", "Erase a cell"),
                   systemImage: "eraser", action: toggleErase)
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(t("Más", "More"))
    }
}

/// Insignia en cápsula (dificultad, «FUE»).
struct MurdokuBadge: View {
    let text: String
    var systemImage: String?
    var color: Color = MurdokuTheme.badge

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text).tracking(1.2)
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12), in: Capsule())
        .overlay { Capsule().strokeBorder(color.opacity(0.65), lineWidth: 1) }
    }
}

/// Datos de la hoja «Caso cerrado»; los prepara `MurdokuGame`.
struct MurdokuClosedCase {
    let english: Bool
    let title: String
    let phrase: String
    let culprit: String
    let culpritIndex: Int
    let culpritColor: Color
    let culpritLines: [(icon: String, text: String)]
    let summary: [(icon: String, text: String)]
    let shareText: String
}

struct MurdokuClosedSheet: View {
    let model: MurdokuClosedCase

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stamped = false

    private func t(_ es: String, _ en: String) -> String { model.english ? en : es }
    private var next: PuzzleKind? { PuzzleProgress.shared.nextPending(after: .murdoku) }

    var body: some View {
        // Si cabe, la hoja se ajusta al contenido (iPad); si no, se desplaza.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }.scrollIndicators(.hidden)
        }
        .environment(\.colorScheme, .dark)
        .presentationSizing(.form.fitted(horizontal: false, vertical: true))
        .presentationBackground(MurdokuTheme.background)
        .presentationCornerRadius(32)
        .onAppear {
            PZHaptics.win()
            if reduceMotion {
                stamped = true
                return
            }
            withAnimation(.spring(duration: 0.45, bounce: 0.35).delay(0.2)) { stamped = true }
            PZFireworks.launch(tint: UIColor(PZ.murdoku))
        }
    }

    private var content: some View {
            VStack(spacing: 20) {
                Text(t("Caso cerrado", "Case closed"))
                    .font(.headline)
                    .foregroundStyle(MurdokuTheme.text)
                    .padding(.top, 4)
                stamp
                VStack(spacing: 10) {
                    Text(model.title)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(MurdokuTheme.text)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(model.phrase)
                        .font(.body)
                        .foregroundStyle(MurdokuTheme.textMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                culpritCard
                summaryCard
                actions
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
    }

    private var stamp: some View {
        Text(t("CASO CERRADO", "CASE CLOSED"))
            .font(.title3.weight(.heavy))
            .tracking(3)
            .foregroundStyle(MurdokuTheme.coral)
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(MurdokuTheme.coral, lineWidth: 3)
            }
            .rotationEffect(.degrees(MurdokuTheme.stampAngle))
            .scaleEffect(stamped ? 1 : 1.7)
            .opacity(stamped ? 1 : 0)
            .padding(.vertical, 10)
            .accessibilityHidden(true)
    }

    private var culpritCard: some View {
        MurdokuCard {
            VStack(alignment: .leading, spacing: 12) {
                MurdokuBadge(text: t("FUE", "IT WAS"), systemImage: "magnifyingglass", color: MurdokuTheme.coral)
                HStack(spacing: 12) {
                    MurdokuAvatarTile(index: model.culpritIndex, color: model.culpritColor, size: 56)
                    Text(model.culprit)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(model.culpritColor)
                }
                ForEach(Array(model.culpritLines.enumerated()), id: \.offset) { _, line in
                    Label(line.text, systemImage: line.icon)
                        .font(.subheadline)
                        .foregroundStyle(MurdokuTheme.textMuted)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var summaryCard: some View {
        MurdokuCard {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(model.summary.enumerated()), id: \.offset) { _, line in
                    Label(line.text, systemImage: line.icon)
                        .font(.body)
                        .foregroundStyle(MurdokuTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 6) {
            Button {
                PZPendingNav.request(.pzNewSameGame, PuzzleKind.murdoku.rawValue)
                dismiss()
            } label: {
                VStack(spacing: 2) {
                    Text(t("Siguiente caso", "Next case")).font(.title3.weight(.medium))
                    Text(t("Nuevo Sabueso", "New Sleuth")).font(.footnote)
                }
                .foregroundStyle(MurdokuTheme.onAccent)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(MurdokuTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                ShareLink(item: model.shareText) {
                    Label(t("Compartir resultado", "Share result"), systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, minHeight: MurdokuTheme.minTarget)
                }
                if let next {
                    Button {
                        PZPendingNav.request(.pzOpenNextGame, next.rawValue)
                        dismiss()
                    } label: {
                        Label(t("Siguiente: \(next.title)", "Next: \(next.title)"), systemImage: "arrow.right")
                            .frame(maxWidth: .infinity, minHeight: MurdokuTheme.minTarget)
                    }
                }
            }
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(MurdokuTheme.accent)
            .buttonStyle(.plain)
        }
        .onDisappear { PZPendingNav.flush() }
    }
}
#endif
