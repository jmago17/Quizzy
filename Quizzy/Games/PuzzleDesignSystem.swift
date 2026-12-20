#if os(iOS)
//
//  PuzzleDesignSystem.swift — News Raider
//  Shared visual tokens. Born in the Juegos tab, now the single source of
//  truth for the whole app so no screen invents its own spacing, radii,
//  type ramp or palette.
//

import SwiftUI
import UIKit

// MARK: - Hardware keyboard

/// UIKit first-responder bridge for custom game boards. `onKeyPress` only
/// fires while SwiftUI's focus engine happens to keep the board focused; on
/// iPad a tapped Button commonly takes that focus. This responder stays in
/// the UIKit responder chain, so letters from a physical keyboard keep
/// reaching custom boards after touch interaction.
struct PZHardwareKey {
    let input: String
    let unmodifiedInput: String
    let modifiers: UIKeyModifierFlags
}

struct PZHardwareKeyCapture: UIViewRepresentable {
    let onKey: (PZHardwareKey) -> Bool

    func makeUIView(context: Context) -> KeyView {
        let view = KeyView()
        view.onKey = onKey
        return view
    }

    func updateUIView(_ uiView: KeyView, context: Context) {
        uiView.onKey = onKey
        uiView.claimFirstResponder()
    }

    final class KeyView: UIView {
        var onKey: ((PZHardwareKey) -> Bool)?

        override var canBecomeFirstResponder: Bool { true }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            claimFirstResponder()
        }

        func claimFirstResponder() {
            guard window != nil, !isFirstResponder else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil else { return }
                _ = self.becomeFirstResponder()
            }
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            var unhandled = Set<UIPress>()
            for press in presses {
                guard let key = press.key else {
                    unhandled.insert(press)
                    continue
                }
                let handled = onKey?(PZHardwareKey(
                    input: key.characters,
                    unmodifiedInput: key.charactersIgnoringModifiers,
                    modifiers: key.modifierFlags
                )) ?? false
                if !handled { unhandled.insert(press) }
            }
            if !unhandled.isEmpty { super.pressesBegan(unhandled, with: event) }
        }
    }
}

// MARK: - Spacing (4pt scale)

enum PZSpace {
    static let xxs: CGFloat = 2
    static let xs:  CGFloat = 4
    static let sm:  CGFloat = 8
    static let md:  CGFloat = 12
    static let lg:  CGFloat = 16
    static let xl:  CGFloat = 24
    static let xxl: CGFloat = 32
    static let screenH: CGFloat = 20
    static let cardPad: CGFloat = 16
    /// Gap between paragraphs of a long read.
    static let paragraph: CGFloat = 14
    /// Extra leading inside a serif paragraph, so body copy breathes like
    /// print instead of stacking at the system's UI leading.
    static let lead: CGFloat = 5
}

// MARK: - Radii

enum PZRadius {
    static let chip:  CGFloat = 10
    static let tile:  CGFloat = 14
    static let card:  CGFloat = 22
    static let hero:  CGFloat = 26
    static let sheet: CGFloat = 28
    static func rect(_ r: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: r, style: .continuous)
    }
}

// MARK: - Type ramp
//
// Diseño «Noche» (docs/DISENO.md): sans del sistema en todo; el peso hace el
// trabajo que antes hacía la serif. Estilos relativos, así que siguen
// Dynamic Type.

enum PZFont {
    static let hero    = Font.largeTitle.weight(.bold)
    static let display = Font.title.weight(.bold)
    static let title   = Font.title3.weight(.semibold)
    static let section = Font.title3.weight(.bold)
    static let metric  = Font.system(.title2, design: .rounded).weight(.semibold)
    static let body    = Font.body
    static let chip    = Font.subheadline.weight(.semibold)
    static let label   = Font.caption.weight(.semibold)
    static let caption = Font.caption
    static let badge   = Font.caption2.weight(.bold)
    static let action  = Font.headline

    static let headline = Font.title2.weight(.bold)
    static let cardTitle = Font.headline
    static let rowTitle  = Font.callout.weight(.semibold)
    static let summary   = Font.subheadline
    static let lede = Font.body
    static let articleLead = Font.title3
    static let article     = Font.body
    static let articleTitle = Font.title.weight(.bold)
    static let footnote = Font.footnote
}

extension View {
    /// Uppercase eyebrow label with tracking. Reserved for eyebrows and dates.
    func pzLabelStyle() -> some View {
        self.font(PZFont.label)
            .textCase(.uppercase)
            .kerning(1.2)
            .foregroundStyle(PZColor.inkSecondary)
    }

    /// Same eyebrow, tinted — used where the label carries the section accent.
    func pzEyebrowStyle(_ color: Color = PZColor.accent) -> some View {
        self.font(PZFont.label)
            .textCase(.uppercase)
            .kerning(1.2)
            .foregroundStyle(color)
    }

    /// Tarjeta: superficie marina con borde de 1 pt, sin sombra.
    func pzCard(_ radius: CGFloat = PZRadius.card, fill: Color = PZColor.surface) -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading)
            .background(fill)
            .clipShape(PZRadius.rect(radius))
            .overlay { PZRadius.rect(radius).stroke(PZColor.hairline, lineWidth: 1) }
    }

    /// The app's one action shape: accent label on an 8% wash inside a 1pt
    /// accent hairline. Never a saturated fill, so a button reads as a stamp on
    /// the paper rather than as chrome borrowed from another app.
    func pzPill(_ color: Color = PZColor.accent, wide: Bool = false) -> some View {
        self.font(PZFont.chip)
            .foregroundStyle(color)
            .padding(.horizontal, PZSpace.lg)
            .padding(.vertical, PZSpace.md - 2)
            .frame(maxWidth: wide ? .infinity : nil)
            .background(PZColor.wash(color), in: Capsule())
            .overlay { Capsule().strokeBorder(color.opacity(0.45), lineWidth: 1) }
    }

    /// La acción principal de una pantalla: cápsula rellena en azul claro.
    /// Una sola por pantalla; las demás usan `pzPill`.
    func pzPrimaryPill() -> some View {
        self.font(PZFont.action)
            .foregroundStyle(PZColor.onAccent)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(PZColor.accent, in: Capsule())
    }
}

/// Insignia en cápsula con texto en mayúsculas: lavado y borde de su color.
/// Lleva siempre texto, así que el estado no depende solo del color.
struct PZCapsuleBadge: View {
    let text: String
    var color: Color = PZColor.accent

    var body: some View {
        Text(text)
            .font(PZFont.badge)
            .kerning(1.2)
            .textCase(.uppercase)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(PZColor.wash(color), in: Capsule())
            .overlay { Capsule().strokeBorder(color.opacity(0.55), lineWidth: 1) }
    }
}

/// 3pt rule that tops an editorial card — the accent appears as a line, never
/// as a saturated fill behind the copy.
struct PZAccentRule: View {
    var color: Color = PZColor.accent
    var body: some View {
        Rectangle().fill(color).frame(height: 3)
    }
}

/// 1pt hairline. The app's only divider: `Divider()` picks up the system's
/// blue-grey separator, which reads cold against the warm paper.
struct PZRule: View {
    var color: Color = PZColor.hairline
    var body: some View {
        Rectangle().fill(color).frame(height: 1)
    }
}

/// Glyph or numeral in accent on an 8% wash disc, ringed with a 1pt hairline.
/// The single badge shape for section marks, briefing ordinals and game icons.
struct PZWashBadge<Content: View>: View {
    var color: Color = PZColor.accent
    var size: CGFloat = 32
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(PZColor.wash(color), in: Circle())
            .overlay { Circle().strokeBorder(color.opacity(0.25), lineWidth: 1) }
    }
}

// MARK: - Colour
//
// Diseño «Noche» (docs/DISENO.md): una sola apariencia, oscura. Los valores
// coinciden con `MurdokuTheme` para que toda la app sea la misma mesa de juego.
// El color señala (icono, insignia, marca); el azul claro es la acción principal.

enum PZColor {
    static var canvas: Color { LiquidDesign.canvas }
    static let surface  = Color(light: "1B2233", dark: "1B2233")
    static let fill     = Color(light: "242C40", dark: "242C40")
    static let hairline = Color(light: "2C3650", dark: "2C3650")
    static let ink          = Color(light: "F4F6FB", dark: "F4F6FB")
    static let inkSecondary = Color(light: "8E97AB", dark: "8E97AB")
    /// Non-text furniture only (chevrons, disabled marks) — below AA on purpose.
    static let inkTertiary  = Color(light: "5E6880", dark: "5E6880")

    /// Acción principal. Contraste con `onAccent`: 9,8:1.
    static let accent = Color(light: "8FC2F2", dark: "8FC2F2")
    static let onAccent = Color(light: "10141D", dark: "10141D")
    static var accentWash: Color { wash(accent) }
    /// Lavado de cualquier tinta. 14 %: sobre marino, menos no se distingue.
    static func wash(_ color: Color) -> Color { color.opacity(0.14) }

    static let success  = Color(light: "5FD0B0", dark: "5FD0B0")
    static let warning  = Color(light: "F2B95C", dark: "F2B95C")
    static let danger   = Color(light: "F0766B", dark: "F0766B")

    /// Wordle states — `present` is deliberately darker than `correct`
    /// so the two stay separable in greyscale.
    static let wCorrect = Color(light: "2F5D50", dark: "4C8877")
    static let wPresent = Color(light: "B26A1F", dark: "D3913F")
    static let wAbsent  = Color(light: "B8B5AE", dark: "4A4A50")
}

// MARK: - Section inks
//
// One ink per news section, in the same desaturated print register as the
// puzzle accents (`PZ`). A section ink only ever appears as an eyebrow, a 3pt
// rule, a badge glyph or an 8% wash — never as a filled band behind copy.
// Every value clears 4.5:1 against `PZColor.surface` in its own appearance.

enum PZSection {
    private static let inks: [String: Color] = [
        "España":                      Color(light: "A8342A", dark: "E08072"),
        "Unión Europea":               Color(light: "2C4A7C", dark: "8FB0E0"),
        "Irán y Oriente Medio":        Color(light: "8A5A2B", dark: "C79A63"),
        "Ucrania":                     Color(light: "7A6A1F", dark: "C4B267"),
        "Mundo":                       Color(light: "2F5D50", dark: "6FA593"),
        "Beasain, Goierri y Gipuzkoa": Color(light: "4A3F7A", dark: "9E93D6"),
        "Deportes":                    Color(light: "B2591F", dark: "E09055"),
        "Economía":                    Color(light: "1F5F73", dark: "5FA3B8"),
        "Sucesos":                     Color(light: "7C2D3E", dark: "C97C8D"),
        "Comics":                      Color(light: "8A3A6B", dark: "C983AF"),
    ]

    /// Ink for a section id. "all", "General" and anything unmapped fall back
    /// to the house accent, so a new RSS category degrades quietly.
    static func color(_ id: String) -> Color { inks[id] ?? PZColor.accent }
}

extension Color {
    /// Hex pair so the palette reads the same as the design tokens.
    init(light: String, dark: String) {
        self.init(uiColor: UIColor { trait in
            UIColor(hex: trait.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        self.init(red:   CGFloat((value & 0xFF0000) >> 16) / 255,
                  green: CGFloat((value & 0x00FF00) >> 8) / 255,
                  blue:  CGFloat(value & 0x0000FF) / 255,
                  alpha: 1)
    }
}

// MARK: - Navigation chrome

enum PZChrome {
    /// Serif navigation titles in ink, so the bar belongs to the same
    /// publication as the content under it. Applied once at launch; only the
    /// text attributes are touched, the (Liquid Glass) backgrounds stay
    /// whatever the system gives us.
    static func applyNavigationAppearance() {
        let bar = UINavigationBar.appearance()
        func styled(_ appearance: UINavigationBarAppearance) -> UINavigationBarAppearance {
            appearance.largeTitleTextAttributes = [
                .font: serif(.largeTitle, weight: .bold),
                .foregroundColor: UIColor(PZColor.ink),
            ]
            appearance.titleTextAttributes = [
                .font: serif(.headline, weight: .semibold),
                .foregroundColor: UIColor(PZColor.ink),
            ]
            return appearance
        }
        bar.standardAppearance = styled(bar.standardAppearance)
        bar.scrollEdgeAppearance = styled(bar.scrollEdgeAppearance ?? {
            let a = UINavigationBarAppearance()
            a.configureWithTransparentBackground()
            return a
        }())
        bar.compactAppearance = bar.compactAppearance.map(styled)
    }

    /// New York at the default size for `style`, still scaled by UIFontMetrics
    /// so navigation titles keep following Dynamic Type.
    private static func serif(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style,
                                        compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        let system = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        guard let descriptor = system.fontDescriptor.withDesign(.serif) else { return system }
        return UIFontMetrics(forTextStyle: style)
            .scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
    }
}

// MARK: - Animation

enum PZAnim {
    static let toast   = Animation.spring(duration: 0.28)
    static let reveal  = Animation.snappy(duration: 0.35)
    static let shuffle = Animation.snappy(duration: 0.45)
    static let fill    = Animation.spring(response: 0.4, dampingFraction: 0.8)
}

// MARK: - Haptics

enum PZHaptics {
    static func tick()    { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func error()   { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    static func win() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }
}

// MARK: - Stat

/// Label over value, used in game status bars.
struct PZStat: View {
    let label: String
    let value: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: PZSpace.xxs) {
            Text(label).pzLabelStyle()
            Text(value)
                .font(PZFont.metric)
                .monospacedDigit()
                .foregroundStyle(PZColor.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

// MARK: - Shake

/// Horizontal shake used to reject an invalid guess.
struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat
    var shakes: CGFloat = 3
    var amplitude: CGFloat = 8

    func effectValue(size: CGSize) -> ProjectionTransform {
        let offset = amplitude * sin(animatableData * .pi * shakes * 2)
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}

// MARK: - Hint button

/// Shared hint affordance: a bulb that reveals part of the solution and adds
/// a time penalty. Every game routes its own "give me something" action
/// through here so the cost and the wording stay identical across the tab.
struct PZHintButton: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    /// Seconds added to the clock each time a hint is taken.
    static let penalty = 120

    let kind: PuzzleKind
    var isAvailable: Bool = true
    var used: Int = 0
    /// Sin el círculo de color: para cuando va en la barra vertical del sistema
    /// (exterior del iPhone Duo), que ya pone su propio fondo de cristal.
    var bare: Bool = false
    let action: () -> Void

    @State private var confirming = false

    var body: some View {
        Button {
            guard isAvailable else { return }
            confirming = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: isAvailable ? "lightbulb.fill" : "lightbulb")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isAvailable ? PZ.color(kind) : PZColor.inkTertiary)
                    .frame(width: 40, height: 40)
                    .background(isAvailable && !bare ? PZColor.wash(PZ.color(kind)) : .clear, in: Circle())
                if used > 0 {
                    Text("\(used)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(3)
                        .background(PZColor.danger, in: Circle())
                        .offset(x: 3, y: -1)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .accessibilityLabel(AppLanguage.text("Pista", "Hint"))
        .accessibilityHint(isAvailable
                           ? AppLanguage.text("Revela parte de la solución y suma dos minutos", "Reveals part of the solution and adds two minutes")
                           : AppLanguage.text("No queda nada que revelar", "Nothing left to reveal"))
        .confirmationDialog(AppLanguage.text("¿Usar una pista?", "Use a hint?"),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button(AppLanguage.text("Revelar (+2 min)", "Reveal (+2 min)")) {
                action()
                PZHaptics.warning()
            }
            Button(AppLanguage.text("Cancelar", "Cancel"), role: .cancel) { }
        } message: {
            Text(AppLanguage.text("Se revelará parte de la solución y se sumarán 2 minutos a tu tiempo.", "Part of the solution will be revealed and 2 minutes added to your time."))
        }
    }
}

/// La bombilla como elemento de barra. En iOS 27.1+ puede ir a la barra vertical
/// del sistema (exterior del iPhone Duo): SwiftUI deja en horizontal las vistas
/// personalizadas salvo que se pida `.verticalPreferred`, y entonces la bombilla
/// se quedaba sola flotando arriba mientras atrás y «?» iban en la vertical.
struct PZHintToolbarItem: ToolbarContent {
    let kind: PuzzleKind
    var isAvailable: Bool = true
    var used: Int = 0
    let action: () -> Void

    var body: some ToolbarContent {
        if #available(iOS 27.1, *) {
            ToolbarItem(placement: .topBarTrailing) {
                PZHintAxisAwareButton(kind: kind, isAvailable: isAvailable, used: used, action: action)
            }
            .axisBehavior(.verticalPreferred)
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                PZHintButton(kind: kind, isAvailable: isAvailable, used: used, action: action)
            }
        }
    }
}

@available(iOS 27.1, *)
private struct PZHintAxisAwareButton: View {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    let kind: PuzzleKind
    let isAvailable: Bool
    let used: Int
    let action: () -> Void

    var body: some View {
        PZHintButton(kind: kind, isAvailable: isAvailable, used: used, bare: verticalEdge != nil, action: action)
    }
}

// MARK: - Título de juego

extension View {
    /// Título de la pantalla de un juego (título de navegación en línea).
    ///
    /// Con la barra del sistema en VERTICAL (pantalla exterior del iPhone Duo) los botones van en
    /// una columna a un lado y el título se quedaba solo en una fila arriba: ~60 pt de alto para
    /// una palabra, en la pantalla más baja de todas. Ahí el título sale de esa fila (que se
    /// cierra sola y queda para el juego) y se escribe girado al pie de la columna de botones,
    /// que estaba vacío. En el resto de pantallas no cambia nada.
    ///
    /// `onlyInColumn`: sin título en la barra horizontal (la pantalla ya lo escribe en su
    /// contenido); solo se muestra cuando puede ir en la columna. Ver `PZBarAxisReader`.
    func pzGameTitle(_ title: String, onlyInColumn: Bool = false) -> some View {
        modifier(PZGameTitle(title: title, onlyInColumn: onlyInColumn))
    }
}

/// Dice al contenido si la barra del sistema va en vertical, es decir, si `pzGameTitle` está
/// escribiendo el título en la columna (y el contenido puede ahorrarse el suyo).
struct PZBarAxisReader<Content: View>: View {
    @ViewBuilder var content: (_ vertical: Bool) -> Content

    var body: some View {
        if #available(iOS 27.1, *) {
            PZBarAxisProbe(content: content)
        } else {
            content(false)
        }
    }
}

@available(iOS 27.1, *)
private struct PZBarAxisProbe<Content: View>: View {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    let content: (Bool) -> Content

    var body: some View { content(verticalEdge != nil) }
}

private struct PZGameTitle: ViewModifier {
    let title: String
    let onlyInColumn: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.modifier(PZAxisAwareGameTitle(title: title, onlyInColumn: onlyInColumn))
        } else {
            content.navigationTitle(onlyInColumn ? "" : title).navigationBarTitleDisplayMode(.inline)
        }
    }
}

@available(iOS 27.1, *)
private struct PZAxisAwareGameTitle: ViewModifier {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    let title: String
    let onlyInColumn: Bool

    /// El título va en la columna: hay barra vertical y hay algo que escribir.
    private var inColumn: Bool { verticalEdge != nil && !title.isEmpty }

    func body(content: Content) -> some View {
        content
            // En la columna el título de navegación se mantiene (VoiceOver, menú de atrás);
            // solo se quita su hueco de la barra.
            .navigationTitle(onlyInColumn && !inColumn ? "" : title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: inColumn ? .title : nil)
            .toolbar {
                if inColumn {
                    // `.bottomBar` en una barra vertical = el pie de la columna. Sin fondo de
                    // cristal: es un rótulo, no un botón.
                    ToolbarItem(placement: .bottomBar) {
                        PZQuarterTurn {
                            // 2026-12-13 (Josu: «aumenta el tamaño del título»): 17 → 22 pt, negrita.
                            Text(title)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(PZColor.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: Self.maxLength)
                                .rotationEffect(.degrees(90))
                        }
                        .accessibilityHidden(true)   // ya lo anuncia el título de navegación
                    }
                    .sharedBackgroundVisibility(.hidden)
                    .axisBehavior(.verticalPreferred)
                }
            }
    }

    /// Largo máximo del rótulo: lo que queda bajo cuatro botones en la exterior del Duo.
    /// Un título más largo encoge y, si aun así no cabe, se corta con puntos.
    private static let maxLength: CGFloat = 230
}

/// Reserva el hueco de una vista girada un cuarto de vuelta (`rotationEffect` no cambia el
/// tamaño que ocupa: sin esto un texto girado seguiría midiendo lo que tumbado).
private struct PZQuarterTurn: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let size = view.sizeThatFits(.unspecified)
        return CGSize(width: size.height, height: size.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
    }
}

// MARK: - Definitions

/// Wraps the system dictionary. iOS ships `UIReferenceLibraryViewController`,
/// so looking a word up needs no bundled data and no network — but it is a
/// *lookup*, not a corpus: you can ask about a term, you cannot enumerate it.
/// That is why the puzzles keep their own word lists for generating and
/// validating, and use this only to explain a word once it has been solved.
struct PZDefinitionView: View {
    let term: String
    var body: some View {
        if AppLanguage.puzzles == .english {
            VStack(alignment: .leading, spacing: PZSpace.md) {
                Text(term.capitalized).font(PZFont.title)
                Text(EnglishPuzzleLexicon.cluePairs.first { $0.0 == term.uppercased() }?.1
                     ?? "No definition is included for this word.")
            }
            .padding(PZSpace.xl)
            .presentationDetents([.medium])
        } else {
            PZSystemDefinitionView(term: term)
        }
    }
}

private struct PZSystemDefinitionView: UIViewControllerRepresentable {
    let term: String

    func makeUIViewController(context: Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term: term)
    }

    func updateUIViewController(_ controller: UIReferenceLibraryViewController,
                                context: Context) {}
}

/// Identifiable wrapper so a word can drive `.sheet(item:)`. Conforming
/// `String` itself would leak a dubious global conformance into the module.
struct PZDefinitionTerm: Identifiable, Equatable {
    let word: String
    var id: String { word }
}

@MainActor
enum PZDictionary {
    /// `dictionaryHasDefinition` es una consulta síncrona al diccionario del sistema (lenta en dispositivo) y se
    /// llamaba en cada render por cada palabra encontrada: en Anygram el lag crecía con las palabras. Se cachea.
    private static var cache: [String: Bool] = [:]

    /// Whether the system can define this word. Returns false when the user has
    /// no Spanish dictionary installed, which is why callers must treat a
    /// missing definition as normal rather than as an error.
    static func hasDefinition(for term: String) -> Bool {
        let english = AppLanguage.puzzles == .english
        let key = (english ? "en|" : "es|") + term.lowercased()
        if let hit = cache[key] { return hit }
        let value = english
            ? EnglishPuzzleLexicon.cluePairs.contains { $0.0 == term.uppercased() }
            : UIReferenceLibraryViewController.dictionaryHasDefinition(forTerm: term.lowercased())
        cache[key] = value
        return value
    }
}

/// Tappable solved word that opens its dictionary entry. Falls back to plain
/// text when the system has nothing to show, so the affordance never lies.
struct PZDefinableWord: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let word: String
    var font: Font = PZFont.chip
    var tint: Color = PZColor.ink

    @State private var showsDefinition = false

    private var isDefinable: Bool { PZDictionary.hasDefinition(for: word) }

    var body: some View {
        Group {
            if isDefinable {
                Button { showsDefinition = true } label: {
                    HStack(spacing: 4) {
                        Text(word.lowercased())
                            .font(font)
                            .foregroundStyle(tint)
                        Image(systemName: "character.book.closed")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tint.opacity(0.55))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(word)
                .accessibilityHint(AppLanguage.text("Toca para ver la definición", "Tap to see the definition"))
            } else {
                Text(word.lowercased())
                    .font(font)
                    .foregroundStyle(tint)
            }
        }
        .sheet(isPresented: $showsDefinition) {
            PZDefinitionView(term: word.lowercased())
                .ignoresSafeArea()
        }
    }
}

/// Horizontal shake, used to reject an answer. `shakes` is animatable, so
/// bumping it by one replays the wobble — even for the same wrong word.
struct PZShake: GeometryEffect {
    var shakes: Int

    var animatableData: CGFloat {
        get { CGFloat(shakes) }
        set { shakes = Int(newValue) }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(translationX: sin(CGFloat(shakes) * .pi * 4) * 8, y: 0))
    }
}
#endif

// MARK: - Volumen («carisma», 2026-11-16)
//
// Probado primero en Anygram y extendido a toda la app: fondo con resplandor del color de cada juego y
// casillas/fichas con volumen (degradado vertical, brillo en el borde superior y sombra). Sustituye a la
// regla "sin sombras" de docs/DISENO.md para el tablero de juego (las tarjetas de la portada siguen planas).

#if os(iOS)
/// Fondo de juego: el marino de siempre con un resplandor del color del juego arriba y otro más tenue abajo.
struct PZGameBackdrop: View {
    var color: Color = PZColor.accent

    var body: some View {
        ZStack {
            PZColor.canvas
            RadialGradient(colors: [color.opacity(0.30), .clear],
                           center: UnitPoint(x: 0.5, y: 0.0), startRadius: 10, endRadius: 520)
            RadialGradient(colors: [color.mix(with: Color(light: "4B5BD6", dark: "4B5BD6"), by: 0.55).opacity(0.18), .clear],
                           center: UnitPoint(x: 0.5, y: 0.88), startRadius: 10, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

/// Colores de una ficha "apagada" (casilla vacía / sin resolver) con volumen.
enum PZVolume {
    static let idleTop    = Color(light: "2A3350", dark: "2A3350")
    static let idleBottom = Color(light: "1A2031", dark: "1A2031")
}

extension View {
    /// Ficha con volumen. `fill` nil = ficha apagada (marino); con color = ficha encendida, con halo si `glow`.
    /// Va DETRÁS del contenido (como `.background`), así que no cambia el tamaño ni el layout de la casilla.
    func pzVolume(_ fill: Color? = nil, radius: CGFloat = PZRadius.tile, glow: Bool = false,
                  circle: Bool = false) -> some View {
        modifier(PZVolumeModifier(fill: fill, radius: radius, glow: glow, circle: circle))
    }
}

private struct PZVolumeModifier: ViewModifier {
    let fill: Color?
    let radius: CGFloat
    let glow: Bool
    let circle: Bool

    func body(content: Content) -> some View {
        let colors: [Color] = fill.map { [$0.mix(with: .white, by: 0.22), $0.mix(with: .black, by: 0.22)] }
            ?? [PZVolume.idleTop, PZVolume.idleBottom]
        let gradient = LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
        let rim = LinearGradient(colors: [.white.opacity(fill == nil ? 0.14 : 0.42), .clear],
                                 startPoint: .top, endPoint: .bottom)
        content
            .background {
                Group {
                    if circle {
                        Circle().fill(gradient).overlay { Circle().stroke(rim, lineWidth: 1) }
                    } else {
                        PZRadius.rect(radius).fill(gradient).overlay { PZRadius.rect(radius).stroke(rim, lineWidth: 1) }
                    }
                }
                .shadow(color: glow && fill != nil ? fill!.opacity(0.45) : .black.opacity(0.4),
                        radius: glow && fill != nil ? 6 : 2, y: glow && fill != nil ? 0 : 2)
            }
    }
}
// MARK: - Cristal de las fichas del icono

/// Acabado «caramelo de cristal» de las fichas del icono de la app (Josu, 2026-12-19): degradado claro arriba y
/// oscuro abajo, franja de brillo en la mitad superior, borde que brilla arriba y se apaga abajo, y sombra.
/// `pzGlassCard` lo aplica a una tarjeta oscura con un tinte suave del juego; `PZCandyTile` es la ficha a color pleno.
extension View {
    /// `candy` = la tarjeta entera de color pleno, como las fichas del icono (interruptor de Ajustes, `PZCardStyle`).
    /// `art`: imagen de la tarjeta de color (`PZCardStyle.cardArt`); si no está en el catálogo se dibuja con `PZCandySurface`.
    func pzGlassCard(_ tint: Color, radius: CGFloat = PZRadius.card, candy: Bool = false, art: String? = nil) -> some View {
        modifier(PZGlassCardModifier(tint: tint, radius: radius, candy: candy, art: art))
    }
}

/// Estilo de las tarjetas de la portada. Ajustes → Portada → «Tarjetas de color» (Josu, 2026-12-19: «quiero verlo yo»).
/// Apagado: marino con cristal y tinte suave. Encendido: tarjeta entera de color con textos en blanco.
enum PZCardStyle {
    static let candyKey = "home.candyCards"

    static func ink(_ candy: Bool) -> Color { candy ? .white : PZColor.ink }
    static func secondary(_ candy: Bool) -> Color { candy ? .white.opacity(0.86) : PZColor.inkSecondary }
    static func tertiary(_ candy: Bool) -> Color { candy ? .white.opacity(0.75) : PZColor.inkTertiary }

    /// Ficha del icono dibujada por Codex (`Tools/candy-art/`, recurso `candy-<id>` en `Assets.xcassets/Candy`).
    /// Si un juego no la tiene, `PZCandyTile` la dibuja con `PZCandySurface`.
    static func art(_ id: String) -> String { "candy-\(id)" }
    /// Tarjeta entera de caramelo (Codex): `candy-<id>-hero` (destacada, 1,19:1) o `candy-<id>-row` (lista, 5:1).
    static func cardArt(_ id: String, hero: Bool) -> String { "candy-\(id)-\(hero ? "hero" : "row")" }
}

private struct PZGlassCardModifier: ViewModifier {
    let tint: Color
    let radius: CGFloat
    let candy: Bool
    let art: String?

    func body(content: Content) -> some View {
        let shape = PZRadius.rect(radius)
        content
            .shadow(color: .black.opacity(candy ? 0.28 : 0), radius: 1.5, y: 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if candy, let art, UIImage(named: art) != nil {
                    // Solo se estira el centro: esquinas (26 pt) y fundidos laterales (60 pt) quedan fijos.
                    Image(art)
                        .resizable(capInsets: EdgeInsets(top: 27, leading: 62, bottom: 27, trailing: 62), resizingMode: .stretch)
                        .shadow(color: .black.opacity(0.45), radius: 7, y: 5)
                } else if candy {
                    PZCandySurface(color: tint.candy, radius: radius, depth: 5)
                } else {
                    glass(shape)
                }
            }
    }

    private func glass(_ shape: RoundedRectangle) -> some View {
                shape
                    .fill(LinearGradient(colors: [PZColor.surface.mix(with: tint, by: 0.14).mix(with: .white, by: 0.06),
                                                  PZColor.surface.mix(with: tint, by: 0.06).mix(with: .black, by: 0.18)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .top) { PZGloss(radius: radius, strength: 0.13) }
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.30), tint.opacity(0.22), .black.opacity(0.35)],
                                                          startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.45), radius: 8, y: 5)
                    .shadow(color: tint.opacity(0.10), radius: 14)
    }
}

/// Franja de brillo de la mitad superior, con el borde inferior suave (como el reflejo de las fichas del icono).
private struct PZGloss: View {
    let radius: CGFloat
    var strength: Double

    var body: some View {
        GeometryReader { geo in
            PZRadius.rect(max(radius - 3, 2))
                .fill(LinearGradient(colors: [.white.opacity(strength), .white.opacity(strength * 0.25), .clear],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: geo.size.height * 0.52)
                .padding(.horizontal, 3)
                .padding(.top, 2)
        }
        .allowsHitTesting(false)
    }
}

/// Ficha de color pleno con el acabado del icono, para el símbolo de cada juego en la portada.
struct PZCandyTile: View {
    let symbol: String
    let color: Color
    var side: CGFloat = 44
    var symbolSize: CGFloat = 18
    /// Sobre una tarjeta del mismo color: ficha de cristal blanco translúcido en vez de color pleno.
    var frosted = false
    /// Imagen de Codex de la ficha (`PZCardStyle.art`); sin ella, se dibuja.
    var art: String? = nil

    var body: some View {
        let radius = side * 0.28
        let shape = PZRadius.rect(radius)
        Group {
            if symbol == PZPixelAlien.symbol {
                PZPixelAlien().frame(width: symbolSize * 1.4, height: symbolSize * 1.4 * 8 / 11)
            } else {
                Image(systemName: symbol).font(.system(size: symbolSize, weight: .heavy))
            }
        }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1.5)
            .frame(width: side, height: side)
            .background {
                if frosted {
                    shape
                        .fill(LinearGradient(colors: [.white.opacity(0.34), .white.opacity(0.12)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(alignment: .top) { PZGloss(radius: radius, strength: 0.40) }
                        .clipShape(shape)
                        .overlay {
                            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.70), .white.opacity(0.10)],
                                                              startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
                        }
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
                } else if let art, UIImage(named: art) != nil {
                    Image(art).resizable().shadow(color: .black.opacity(0.40), radius: 3, y: 2)
                } else {
                    PZCandySurface(color: color.candy, radius: radius, depth: max(2, side * 0.06))
                }
            }
    }
}

/// Marcianito pixelado (icono de Marcianitos en la portada; no hay símbolo del sistema). Diseño propio de
/// 11×8 píxeles al estilo de los arcades de los 70, sin calcar ningún sprite concreto (2026-12-20).
struct PZPixelAlien: View {
    static let symbol = "kuizzy.pixel-alien"
    private static let rows = [
        "...X...X...",
        "....X.X....",
        "..XXXXXXX..",
        ".XXXXXXXXX.",
        ".XX..X..XX.",
        ".XXXXXXXXX.",
        "..X.X.X.X..",
        ".X.......X.",
    ]
    var body: some View {
        Canvas { ctx, size in
            let px = min(size.width / 11, size.height / 8)
            let ox = (size.width - px * 11) / 2, oy = (size.height - px * 8) / 2
            var path = Path()
            for (r, row) in Self.rows.enumerated() {
                for (c, ch) in row.enumerated() where ch == "X" {
                    path.addRect(CGRect(x: ox + CGFloat(c) * px, y: oy + CGFloat(r) * px, width: px + 0.3, height: px + 0.3))
                }
            }
            ctx.fill(path, with: .foreground)
        }
        .accessibilityHidden(true)
    }
}

extension Color {
    /// El color del juego llevado a caramelo: más saturado y más luminoso que la paleta «Noche», que es apagada a propósito.
    var candy: Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return Color(hue: h, saturation: min(0.9, s * 1.25 + 0.05), brightness: min(0.96, b * 1.08 + 0.06), opacity: a)
    }
}

/// Superficie de caramelo como las fichas del icono: color vivo casi liso, canto con grosor (labio oscuro abajo), bisel
/// acolchado (luz arriba-izquierda, sombra abajo-derecha), filo de brillo arriba y media luna de brillo húmedo.
struct PZCandySurface: View {
    let color: Color
    let radius: CGFloat
    /// Grosor del canto, en puntos: sombra interior abajo, dentro de la misma pieza (antes un labio desplazado debajo,
    /// que se leía como otra capa: comparado con la ficha de Codex el 2026-12-19).
    var depth: CGFloat = 4

    var body: some View {
        let shape = PZRadius.rect(radius)
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let bevel = min(max(min(w, h) * 0.11, 4), 14)
            ZStack {
                // Cara: un pelo más clara arriba a la izquierda.
                shape.fill(LinearGradient(colors: [color.mix(with: .white, by: 0.12), color, color.mix(with: .black, by: 0.05)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                // Grosor: el borde de abajo se oscurece por dentro.
                shape.strokeBorder(LinearGradient(colors: [.clear, .clear, color.mix(with: .black, by: 0.45)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: depth * 1.6)
                    .blur(radius: depth * 0.7)
                // Bisel acolchado ancho y difuminado: luz arriba-izquierda, sombra abajo-derecha.
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.50), .white.opacity(0.06), .black.opacity(0.22)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: bevel)
                    .blur(radius: bevel * 0.6)
                // Media luna de brillo húmedo pegada arriba.
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.10), .clear],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: w - bevel * 2, height: min(h * 0.36, max(bevel * 2.6, 14)))
                    .blur(radius: bevel * 0.3)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, bevel * 0.35)
                // Filo de luz fino en el canto superior y borde exterior algo más oscuro.
                shape.inset(by: 1).stroke(LinearGradient(colors: [.white.opacity(0.80), .white.opacity(0)],
                                                         startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.3)), lineWidth: 1.2)
                shape.strokeBorder(color.mix(with: .black, by: 0.30).opacity(0.6), lineWidth: 0.75)
            }
            .clipShape(shape)
        }
        .shadow(color: .black.opacity(0.45), radius: 7, y: 5)
        .allowsHitTesting(false)
    }
}

// MARK: - Borde fundido de tiras desplazables

/// Funde el borde de una tira horizontal SOLO del lado donde queda contenido oculto, en vez de cortarlo en seco
/// (Josu, 2026-12-12, en la pantalla exterior del Duo). Va sobre el `ScrollView(.horizontal)`.
private struct PZEdgeFade: ViewModifier {
    var width: CGFloat
    @State private var hidden = Hidden()

    struct Hidden: Equatable {
        var leading = false
        var trailing = false
    }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Hidden.self) { g in
                Hidden(leading: g.contentOffset.x > 1,
                       trailing: g.contentOffset.x + g.containerSize.width < g.contentSize.width - 1)
            } action: { _, now in hidden = now }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [hidden.leading ? .clear : .black, .black],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: width)
                    Color.black
                    LinearGradient(colors: [.black, hidden.trailing ? .clear : .black],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: width)
                }
            }
            .animation(.easeOut(duration: 0.15), value: hidden)
    }
}

extension View {
    /// Borde fundido donde una tira horizontal tiene más contenido (ver `PZEdgeFade`).
    func pzEdgeFade(width: CGFloat = 28) -> some View { modifier(PZEdgeFade(width: width)) }
}
#endif
