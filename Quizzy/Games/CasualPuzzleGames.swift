#if os(iOS)
//
//  CasualPuzzleGames.swift — News Raider
//  Anygram. (Trivial 10 en 60 y Cifras retirados el 2026-11-23; Hashtag el 2026-12-20, sustituido por Flotilla.)
//

import SwiftUI
import Combine
import UIKit

// MARK: - Anygram crossed-word game

/// Rueda de letras. Vive aparte para que la posición del dedo (`dragLocation`, que cambia
/// en cada evento táctil) solo reconstruya la rueda y no todo el juego: antes cada
/// movimiento rehacía el tablero, la lista de palabras y el fondo, y el trazo iba con retraso.
#if DEBUG
private enum AnygramAutoWin { static var used = false }
#endif

private struct AnygramWheel: View {
    let letters: [Character]
    let side: CGFloat
    @Binding var selected: [Int]
    let onSubmit: () -> Void
    @State private var dragLocation: CGPoint?

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, side)
            let center = CGPoint(x: side / 2, y: side / 2)
            let radius = side * 0.34
            // Rueda grande (interior del iPhone Duo, iPad): letras y puntería crecen con ella.
            let scale = max(1, side / 196)
            let positions = letters.indices.map { index in
                let angle = (Double(index) / Double(letters.count)) * Double.pi * 2 - Double.pi / 2
                return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            }

            ZStack {
                // Disco con volumen: degradado radial del color del juego, borde con brillo arriba y sombra.
                Circle()
                    .fill(RadialGradient(colors: [PZ.anygram.opacity(0.30), PZColor.surface],
                                         center: .center, startRadius: 0, endRadius: side * 0.55))
                    .overlay {
                        Circle().stroke(LinearGradient(colors: [.white.opacity(0.18), PZ.anygram.opacity(0.15)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
                    }
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 8)

                Path { path in
                    guard let first = selected.first else { return }
                    path.move(to: positions[first])
                    for index in selected.dropFirst() { path.addLine(to: positions[index]) }
                    if let dragLocation { path.addLine(to: dragLocation) }
                }
                .stroke(PZ.anygram, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                .opacity(selected.isEmpty ? 0 : 0.65)

                ForEach(letters.indices, id: \.self) { index in
                    let isSelected = selected.contains(index)
                    AnygramWheelLetter(letter: letters[index], selected: isSelected, scale: scale)
                        .position(positions[index])
                        .accessibilityLabel(AppLanguage.text("Letra \(String(letters[index]))", "Letter \(String(letters[index]))"))
                        .accessibilityValue(isSelected ? AppLanguage.text("seleccionada", "selected") : "")
                }
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragLocation = value.location
                        guard let index = positions.indices.min(by: {
                            hypot(positions[$0].x - value.location.x, positions[$0].y - value.location.y)
                                < hypot(positions[$1].x - value.location.x, positions[$1].y - value.location.y)
                        }), hypot(positions[index].x - value.location.x, positions[index].y - value.location.y) < 30 * scale,
                              !selected.contains(index) else { return }
                        selected.append(index)
                        PZHaptics.tick()
                    }
                    .onEnded { _ in
                        onSubmit()
                        dragLocation = nil
                    }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(AppLanguage.text("Rueda de letras", "Letter wheel"))
            .accessibilityValue(letters.map(String.init).joined(separator: ", "))
        }
        .frame(height: side)
    }
}

/// Casilla del tablero con volumen (ficha): degradado vertical, brillo arriba y sombra. Al descubrirse se llena
/// con el color del juego y la letra entra con un rebote; `delay` hace una ola por filas/columnas.
private struct AnygramTile: View {
    let letter: Character
    let shown: Bool
    let size: CGFloat
    let delay: Double

    var body: some View {
        let shape = PZRadius.rect(PZRadius.tile)
        ZStack {
            shape.fill(LinearGradient(
                colors: shown ? [PZ.anygram.mix(with: .white, by: 0.25), PZ.anygram.mix(with: .black, by: 0.25)]
                              : [Color(light: "2A3350", dark: "2A3350"), Color(light: "1A2031", dark: "1A2031")],
                startPoint: .top, endPoint: .bottom))
            shape.stroke(LinearGradient(colors: [.white.opacity(shown ? 0.45 : 0.14), .clear],
                                        startPoint: .top, endPoint: .bottom), lineWidth: 1)
            Text(shown ? String(letter) : "")
                .font(.system(size: min(max(22, size * 0.5), size * 0.52), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
                .scaleEffect(shown ? 1 : 0.4)
                .opacity(shown ? 1 : 0)
        }
        .frame(width: size, height: size)
        .shadow(color: shown ? PZ.anygram.opacity(0.45) : .black.opacity(0.4), radius: shown ? 6 : 2, y: shown ? 0 : 2)
        .animation(.spring(response: 0.45, dampingFraction: 0.65).delay(delay), value: shown)
    }
}

/// Letra de la rueda como ficha en relieve; seleccionada se enciende y crece un poco.
private struct AnygramWheelLetter: View {
    let letter: Character
    let selected: Bool
    var scale: CGFloat = 1

    var body: some View {
        Text(String(letter))
            .font(.system(size: 23 * scale, weight: .heavy, design: .rounded))
            .foregroundStyle(selected ? .white : PZ.anygram.mix(with: .white, by: 0.35))
            .frame(width: 44 * scale, height: 44 * scale)
            .background {
                Circle().fill(LinearGradient(
                    colors: selected ? [PZ.anygram.mix(with: .white, by: 0.2), PZ.anygram.mix(with: .black, by: 0.2)]
                                     : [Color(light: "323B58", dark: "323B58"), Color(light: "1E2538", dark: "1E2538")],
                    startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                Circle().stroke(LinearGradient(colors: [.white.opacity(selected ? 0.5 : 0.2), .clear],
                                               startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
            }
            .shadow(color: selected ? PZ.anygram.opacity(0.6) : .black.opacity(0.45), radius: selected ? 8 : 3, y: selected ? 0 : 3)
            .scaleEffect(selected ? 1.12 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: selected)
    }
}

/// Tablero de Anygram. `Equatable` + `.equatable()`: no se recalcula al seleccionar letras ni con el segundero
/// (antes todo `AnygramGame` se re-evaluaba en cada letra y cada segundo).
private struct AnygramBoard: View, Equatable {
    let rows: Int
    let cols: Int
    let english: Bool
    let maxHeight: CGFloat
    /// Tope de ancho del tablero y de lado de casilla: 300 y 44 en un iPhone; más en ventanas amplias.
    var widthCap: CGFloat = 300
    var tileCap: CGFloat = 44
    /// Arriba en un iPhone; centrado en su hueco cuando la ventana es amplia y sobra alto.
    var centered = false
    let cells: [GridCell: Character]
    let shown: Set<GridCell>
    let found: Int
    let total: Int

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 3
            let available = min(geo.size.width, widthCap)
            let widthTile = min(tileCap, (available - spacing * CGFloat(cols - 1)) / CGFloat(cols))
            // Alto real ofrecido (ya limitado por maxHeight en inglés). Antes el español
            // solo miraba el ancho y desbordaba en pantallas bajas.
            let heightTile = (min(geo.size.height, maxHeight) - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            let tile = max(14, min(widthTile, heightTile))
            let width = tile * CGFloat(cols) + spacing * CGFloat(cols - 1)
            let height = tile * CGFloat(rows) + spacing * CGFloat(rows - 1)

            VStack(spacing: spacing) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(0..<cols, id: \.self) { col in
                            let cell = GridCell(row: row, col: col)
                            if let letter = cells[cell] {
                                AnygramTile(letter: letter, shown: shown.contains(cell), size: tile,
                                            delay: Double(row + col) * 0.045)
                            } else {
                                Color.clear.frame(width: tile, height: tile)
                            }
                        }
                    }
                }
            }
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: centered ? .center : .top)
        }
        .frame(maxHeight: maxHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppLanguage.text("Tablero de palabras cruzadas", "Crossed-word board"))
        .accessibilityValue(AppLanguage.text("\(found) de \(total) palabras reveladas", "\(found) of \(total) words revealed"))
    }
}

/// Tira de palabras encontradas: igual que el tablero, solo se recalcula cuando cambian las palabras.
private struct AnygramFoundStrip: View, Equatable {
    let targets: [String]
    let extras: [String]
    let total: Int
    let english: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(AppLanguage.text("TABLERO  \(targets.count)/\(total)", "BOARD  \(targets.count)/\(total)")).pzLabelStyle()
                Spacer()
                Text(AppLanguage.text("OTRAS  \(extras.count)", "EXTRAS  \(extras.count)")).pzLabelStyle()
                // Cada `AnygramGame.extrasPerFreeLetter` extras regalan una letra: muestra cuánto falta.
                Text("· \(extras.count % AnygramGame.extrasPerFreeLetter)/\(AnygramGame.extrasPerFreeLetter)")
                    .pzLabelStyle()
                    .accessibilityLabel(AppLanguage.text(
                        "\(AnygramGame.extrasPerFreeLetter - extras.count % AnygramGame.extrasPerFreeLetter) palabras extra para la próxima letra gratis",
                        "\(AnygramGame.extrasPerFreeLetter - extras.count % AnygramGame.extrasPerFreeLetter) extra words to the next free letter"))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(targets, id: \.self) { word in chip(word, tint: PZ.anygram) }
                    if !targets.isEmpty && !extras.isEmpty { Divider().frame(height: 24) }
                    ForEach(extras, id: \.self) { word in chip(word, tint: PZColor.inkSecondary) }
                    if targets.isEmpty && extras.isEmpty {
                        Text(AppLanguage.text("Las palabras encontradas aparecerán aquí", "Your found words will appear here"))
                            .font(PZFont.caption)
                            .foregroundStyle(PZColor.inkSecondary)
                    }
                }
            }
            .frame(height: 34)
            .pzEdgeFade(width: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(PZColor.surface, in: PZRadius.rect(PZRadius.card))
    }

    private func chip(_ word: String, tint: Color) -> some View {
        Group {
            if english {
                // System dictionaries follow installed OS dictionaries, not the in-app language.
                Text(word).font(PZFont.caption).foregroundStyle(tint)
            } else {
                PZDefinableWord(word: word, font: PZFont.caption, tint: tint)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(PZColor.wash(tint), in: Capsule())
    }
}

struct AnygramGame: View {
    /// Cada tantas palabras extra (válidas, fuera del tablero) se revela gratis una letra.
    static let extrasPerFreeLetter = 3
    let puzzle: AnygramPuzzle
    /// Calculado una vez: `puzzle.boardCells` reconstruye el diccionario entero en cada acceso.
    private let boardCells: [GridCell: Character]
    init(puzzle: AnygramPuzzle) {
        self.puzzle = puzzle
        self.boardCells = puzzle.boardCells
    }
    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var selected: [Int] = []
    @State private var found = Set<String>()
    @State private var extraWords = Set<String>()
    @State private var hintedCells = Set<GridCell>()
    @State private var elapsed = 0
    @State private var finished = false
    @State private var toast: PZToast?
    @State private var result: PZResult?
    @FocusState private var hardwareKeyboardFocused: Bool
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var candidate: String { String(selected.map { puzzle.letters[$0] }) }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 760
            // Pantalla baja (exterior del iPhone Duo, ~580 pt útiles; iPhone en apaisado
            // no llega aquí porque no cabe de todos modos): rueda algo menor para dejar
            // alto al tablero.
            let short = geo.size.height < 640
            // Ventana ancha y alta (interior del iPhone Duo, iPad en vertical): con los topes de
            // iPhone el tablero se quedaba en un tercio del ancho y la rueda en 196 pt, con un
            // hueco grande en medio. Aquí crecen los dos. Un iPhone no llega a 600 pt de ancho.
            let roomy = geo.size.width >= 600 && geo.size.height >= 800
            // Ventana apaisada (interior del iPhone Duo girada, iPad e iPhone en apaisado): apilado,
            // el tablero quedaba diminuto en el centro con los lados vacíos (y en un iPhone ni
            // cabía). Tablero a un lado con todo el alto; rueda y palabras al otro.
            let wide = geo.size.width >= 700 && geo.size.width > geo.size.height * 1.2
            let english = puzzle.id.hasPrefix("en-")
            if wide {
                HStack(spacing: PZSpace.xl) {
                    VStack(spacing: 8) {
                        header
                        crosswordBoard(maxHeight: english ? 320 : .infinity, roomy: true)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                    VStack(spacing: 6) {
                        candidateLabel(height: 28)
                        wheel(side: min(250, max(150, geo.size.height - 150)))
                        foundWords
                    }
                    .frame(width: min(max(geo.size.width * 0.38, 300), 380))
                    .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, PZSpace.screenH)
                .padding(.top, 4)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
            VStack(spacing: compact ? 5 : 8) {
                header
                // El tablero se queda con el alto que sobra (prioridad sobre el Spacer)
                // y encoge sus casillas para caber: antes, en español, ignoraba el
                // límite y en pantallas bajas se montaba encima de la rueda.
                crosswordBoard(maxHeight: english ? (roomy ? 320 : (compact ? 190 : 220)) : .infinity,
                               roomy: roomy)
                    .padding(.bottom, compact ? 12 : 18)
                    .layoutPriority(1)

                // Lo que el tablero no usa (inglés, o tableros pequeños) baja la
                // rueda y la tira de palabras al fondo, como antes.
                Spacer(minLength: 0)

                candidateLabel(height: compact ? 28 : 34)

                wheel(side: roomy ? 250 : (short ? 160 : (compact ? 176 : 196)))
                foundWords
            }
            .padding(.horizontal, PZSpace.screenH)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: 560, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity)
            }
        }
        .background(PZGameBackdrop(color: PZ.anygram))
        .background {
            PZHardwareKeyCapture { handleCapturedHardwareKey($0) }
                .frame(width: 1, height: 1)
                .accessibilityHidden(true)
        }
        .focusable(interactions: .activate)
        .focused($hardwareKeyboardFocused)
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            handleHardwareKey(press)
        }
        .simultaneousGesture(TapGesture().onEnded { claimHardwareKeyboardFocus() })
        .pzGameTitle("Anygram")
        .onAppear {
            elapsed = progress.elapsed(puzzle.id)
            let savedWords = progress.found(puzzle.id)
            found = Set(savedWords.filter { puzzle.answers.contains($0) })
            extraWords = Set(savedWords.compactMap { value in
                value.hasPrefix("extra:") ? String(value.dropFirst(6)) : nil
            })
            hintedCells = Set(progress.fill(puzzle.id).keys.compactMap { key in
                let parts = key.split(separator: ",").compactMap { Int($0) }
                guard parts.count == 2 else { return nil }
                return GridCell(row: parts[0], col: parts[1])
            })
            claimHardwareKeyboardFocus()
            // Partidas guardadas atascadas: palabras completadas solo con letras reveladas.
            absorbCompletedWords()
            #if DEBUG
            // Ayuda de verificación: NR_AUTOWIN=1 termina la partida al abrirla para llegar a la hoja de resultado.
            if ProcessInfo.processInfo.environment["NR_AUTOWIN"] == "1", !AnygramAutoWin.used {
                AnygramAutoWin.used = true
                Task { @MainActor in try? await Task.sleep(for: .seconds(1)); finish() }
            }
            // Ayuda para capturas: NR_ANYFOUND=n descubre n palabras (sin guardar) para ver tablero y animación.
            if let n = Int(ProcessInfo.processInfo.environment["NR_ANYFOUND"] ?? "") {
                Task { @MainActor in
                    for word in puzzle.answers.prefix(n) {
                        try? await Task.sleep(for: .seconds(0.8))
                        found.insert(word)
                    }
                }
            }
            #endif
        }
        .onReceive(tick) { _ in
            guard !finished else { return }
            elapsed += 1
            if elapsed % 5 == 0 { progress.setElapsed(puzzle.id, elapsed) }
        }
        .sheet(item: $result) { PZResultSheet(result: $0) }
        .pzToast($toast)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { hintsMenu }
        }
        .pzRules(.anygram)
    }

    /// La palabra que se va formando (o la invitación a deslizar).
    private func candidateLabel(height: CGFloat) -> some View {
        Text(candidate.isEmpty ? AppLanguage.text("Desliza para formar una palabra", "Swipe to form a word") : candidate)
            .font(candidate.isEmpty ? PZFont.body : PZFont.title)
            .foregroundStyle(candidate.isEmpty ? PZColor.inkTertiary : PZ.anygram)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(height: height)
            .accessibilityLabel(candidate.isEmpty ? AppLanguage.text("Ninguna letra seleccionada", "No letters selected") : candidate)
    }

    private var header: some View {
        HStack {
            PZStat(label: AppLanguage.text("ENCONTRADAS", "FOUND"), value: "\(found.count)/\(puzzle.answers.count)")
            Spacer()
            PZStat(label: AppLanguage.text("TIEMPO", "TIME"), value: PuzzleTiming.clock(TimeInterval(elapsed)), alignment: .trailing)
        }
    }

    private func crosswordBoard(maxHeight: CGFloat, roomy: Bool = false) -> some View {
        AnygramBoard(rows: puzzle.boardRows, cols: puzzle.boardCols, english: puzzle.id.hasPrefix("en-"),
                     maxHeight: maxHeight, widthCap: roomy ? .infinity : 300, tileCap: roomy ? 60 : 44, centered: roomy,
                     cells: boardCells, shown: revealedCells.union(hintedCells),
                     found: found.count, total: puzzle.answers.count)
            .equatable()
    }

    private var revealedCells: Set<GridCell> {
        var set = Set<GridCell>()
        for entry in puzzle.entries where found.contains(entry.word) { set.formUnion(entry.cells) }
        return set
    }

    /// The board starts completely blank: only found words and paid hints show
    /// letters, so no answer is given away for free.
    private func isHint(_ cell: GridCell) -> Bool {
        hintedCells.contains(cell)
    }

    private var nextHiddenCell: GridCell? {
        let revealed = revealedCells
        return puzzle.entries
            .filter { !found.contains($0.word) }
            .flatMap(\.cells)
            .first { !isHint($0) && !revealed.contains($0) }
    }

    private var nextHiddenEntry: AnygramPuzzle.Entry? {
        puzzle.entries.first { !found.contains($0.word) }
    }

    private var hintsMenu: some View {
        Menu {
            Button {
                revealLetter()
            } label: {
                Label(AppLanguage.text("Revelar letra · +30 s", "Reveal a letter · +30 s"), systemImage: "character.cursor.ibeam")
            }
            .disabled(nextHiddenCell == nil)

            Button {
                revealWord()
            } label: {
                Label(AppLanguage.text("Revelar palabra · +90 s", "Reveal a word · +90 s"), systemImage: "text.badge.checkmark")
            }
            .disabled(nextHiddenEntry == nil)
        } label: {
            Image(systemName: "lightbulb")
                .foregroundStyle(PZ.anygram)
        }
        .accessibilityLabel(AppLanguage.text("Pistas", "Hints"))
        .accessibilityHint(AppLanguage.text("Las pistas añaden una penalización al tiempo", "Hints add a time penalty"))
    }

    private func wheel(side: CGFloat) -> some View {
        AnygramWheel(letters: puzzle.letters, side: side, selected: $selected, onSubmit: submit)
    }

    private var foundWords: some View {
        AnygramFoundStrip(targets: puzzle.answers.filter(found.contains), extras: extraWords.sorted(),
                          total: puzzle.answers.count, english: puzzle.id.hasPrefix("en-"))
            .equatable()
    }

    private func persistWords() {
        let targets = puzzle.answers.filter(found.contains)
        let extras = extraWords.sorted().map { "extra:" + $0 }
        progress.setFound(puzzle.id, targets + extras)
    }

    private func distance(_ lhs: CGPoint, _ rhs: CGPoint) -> CGFloat {
        hypot(lhs.x - rhs.x, lhs.y - rhs.y)
    }

    private func handleHardwareKey(_ press: KeyPress) -> KeyPress.Result {
        guard !finished else { return .ignored }
        if press.key == .delete {
            if !selected.isEmpty { selected.removeLast(); PZHaptics.tick() }
            return .handled
        }
        if press.key == .return {
            submit()
            return .handled
        }
        let text = press.characters.uppercased()
        guard text.count == 1, let letter = text.first,
              let index = puzzle.letters.indices.first(where: {
                  puzzle.letters[$0] == letter && !selected.contains($0)
              }) else { return .ignored }
        selected.append(index)
        PZHaptics.tick()
        return .handled
    }

    private func handleCapturedHardwareKey(_ key: PZHardwareKey) -> Bool {
        guard !finished else { return false }
        switch key.unmodifiedInput {
        case UIKeyCommand.inputDelete:
            if !selected.isEmpty { selected.removeLast(); PZHaptics.tick() }
            return true
        case "\r", "\n":
            submit()
            return true
        default:
            let text = key.unmodifiedInput.uppercased()
            guard text.count == 1, let letter = text.first,
                  let index = puzzle.letters.indices.first(where: {
                      puzzle.letters[$0] == letter && !selected.contains($0)
                  }) else { return false }
            selected.append(index)
            PZHaptics.tick()
            return true
        }
    }

    /// Wheel buttons can become the focused element. Move focus back to this
    /// input surface after their action so letter keys keep working on iPad.
    private func claimHardwareKeyboardFocus() {
        Task { @MainActor in
            await Task.yield()
            hardwareKeyboardFocused = true
        }
    }

    /// Revela la siguiente casilla oculta y la guarda (en `fill`, como las pistas pagadas).
    /// Devuelve false si ya no queda ninguna.
    @discardableResult
    private func revealNextCell() -> Bool {
        guard let cell = nextHiddenCell else { return false }
        withAnimation(PZAnim.reveal) { _ = hintedCells.insert(cell) }
        progress.setFill(puzzle.id, Dictionary(uniqueKeysWithValues: hintedCells.map {
            ("\($0.row),\($0.col)", String(boardCells[$0] ?? " "))
        }))
        absorbCompletedWords()
        return true
    }

    /// Da por encontradas las respuestas que ya tienen todas sus casillas a la vista (letras reveladas
    /// y cruces) y termina si eran las últimas. Antes no se contaban y la partida no acababa nunca.
    private func absorbCompletedWords() {
        guard !finished else { return }
        let words = puzzle.wordsCompleted(shown: revealedCells.union(hintedCells), found: found)
        guard !words.isEmpty else { return }
        withAnimation(PZAnim.reveal) { found.formUnion(words) }
        persistWords()
        if found.count == puzzle.answers.count { finish() }
    }

    private func revealLetter() {
        guard revealNextCell() else { return }
        elapsed += 30
        progress.setElapsed(puzzle.id, elapsed)
        toast = PZToast(text: AppLanguage.text("Letra revelada · +30 s", "Letter revealed · +30 s"), kind: .info)
        PZHaptics.warning()
    }

    private func revealWord() {
        guard let entry = nextHiddenEntry else { return }
        elapsed += 90
        withAnimation(PZAnim.reveal) { _ = found.insert(entry.word) }
        progress.setElapsed(puzzle.id, elapsed)
        persistWords()
        toast = PZToast(text: AppLanguage.text("\(entry.word) revelada · +90 s", "\(entry.word) revealed · +90 s"), kind: .info)
        PZHaptics.warning()
        if found.count == puzzle.answers.count { finish() } else { absorbCompletedWords() }
    }

    private func submit() {
        defer {
            withAnimation(PZAnim.reveal) {
                selected.removeAll()
            }
        }
        guard selected.count >= 3 else {
            if !selected.isEmpty {
                toast = PZToast(text: AppLanguage.text("Las palabras deben tener al menos 3 letras", "Words must have at least 3 letters"), kind: .error)
                PZHaptics.error()
            }
            return
        }
        if puzzle.answers.contains(candidate) {
            guard !found.contains(candidate) else {
                toast = PZToast(text: AppLanguage.text("Ya habías encontrado \(candidate)", "You already found \(candidate)"), kind: .info)
                PZHaptics.warning()
                return
            }
            found.insert(candidate)
            persistWords()
            PZHaptics.success()
            if found.count == puzzle.answers.count { finish() } else { absorbCompletedWords() }
            return
        }

        guard (puzzle.id.hasPrefix("en-") ? EnglishPuzzleLexicon.wordSet : PuzzleLexicon.wordSet).contains(candidate) else {
            toast = PZToast(text: AppLanguage.text("«\(candidate)» no está en el diccionario", "“\(candidate)” is not in this curated dictionary"), kind: .error)
            PZHaptics.error()
            return
        }
        guard !extraWords.contains(candidate) else {
            toast = PZToast(text: AppLanguage.text("Ya habías encontrado \(candidate)", "You already found \(candidate)"), kind: .info)
            PZHaptics.warning()
            return
        }
        extraWords.insert(candidate)
        persistWords()
        // Solo se regala en el momento de llegar a 3, 6, 9… extras: al reabrir la partida no se repite,
        // porque la casilla ya quedó guardada en `fill`.
        if extraWords.count % Self.extrasPerFreeLetter == 0, revealNextCell() {
            toast = PZToast(text: AppLanguage.text("Palabra extra: \(candidate) · ¡letra gratis!", "Extra word: \(candidate) · free letter!"), kind: .success)
        } else {
            toast = PZToast(text: AppLanguage.text("Palabra extra: \(candidate)", "Extra word: \(candidate)"), kind: .success)
        }
        PZHaptics.success()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        progress.markDone(puzzle.id)
        progress.setElapsed(puzzle.id, elapsed)
        progress.recordTime(TimeInterval(max(5, elapsed)), kind: .anygram, puzzleID: puzzle.id)
        progress.noteDayIfComplete()
        result = PZResult(
            kind: .anygram,
            didWin: true,
            headline: AppLanguage.text("¡Tablero completo!", "Board complete!"),
            detail: AppLanguage.text("Has revelado todas las palabras cruzadas", "You revealed all the crossing words"),
            metrics: [(AppLanguage.text("Palabras", "Words"), "\(found.count)"),
                      (AppLanguage.text("Tiempo", "Time"), PuzzleTiming.clock(TimeInterval(elapsed)))],
            shareText: AppLanguage.text("NewsRaider Anygram · \(found.count) palabras · \(PuzzleTiming.clock(TimeInterval(elapsed)))", "NewsRaider Anygram · \(found.count) words · \(PuzzleTiming.clock(TimeInterval(elapsed)))"))
    }
}
#endif
