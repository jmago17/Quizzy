//
//  WatchPalabroView.swift — Quizzy Watch
//  Palabro (5 letras, 6 intentos). Las reglas son las del iPhone (`WordlePuzzle.evaluate`).
//  Desde 2026-12-02 se escribe con un teclado PROPIO con las letras coloreadas (verde, ámbar, gris =
//  descartada), como el del iPhone: Josu, «es muy difícil jugar porque el teclado no te marca qué letras
//  ya se han usado». El teclado del sistema no se puede colorear; queda debajo como alternativa (dictado
//  o garabato). Orden alfabético, 7 por fila (cabe en 41 mm); en español con Ñ.
//  Intentos guardados en `PuzzleProgress.found(id)`, igual que en el iPhone.
//

import SwiftUI

struct WatchPalabroView: View {
    let puzzle: WordlePuzzle
    let onAnother: () -> Void

    @ObservedObject private var progress = PuzzleProgress.shared
    @State private var guesses: [String] = []
    @State private var input = ""
    @State private var typed = ""
    @State private var elapsed = 0
    @State private var notice: WNotice?
    @State private var loaded = false

    private static let rows = 6
    private var won: Bool { guesses.last == puzzle.answer }
    private var finished: Bool { won || guesses.count >= Self.rows }
    private var english: Bool { puzzle.id.hasPrefix("en-") }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 6) {
                    grid
                    WNoticeText(notice: $notice)
                    if finished {
                        WResultPanel(kind: .wordle, won: won,
                                     headline: won ? AppLanguage.text("¡Acertaste!", "Solved!") : puzzle.answer,
                                     detail: won
                                        ? AppLanguage.text("\(guesses.count)/6 · \(wTime(elapsed))", "\(guesses.count)/6 · \(wTime(elapsed))")
                                        : AppLanguage.text("Era la palabra", "That was the word"),
                                     onAnother: onAnother)
                    } else {
                        // Lo que se va escribiendo, pegado al teclado: con el teclado a la vista la rejilla
                        // queda arriba (se sube con la Corona) y sin esto no se vería la palabra.
                        typedStrip.id("keys")
                        keyboard
                        // Alternativa: dictado o garabato con la entrada del sistema.
                        TextField(AppLanguage.text("Dictar o escribir", "Dictate or scribble"), text: $input)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onSubmit { submit(input); input = "" }
                            .font(.caption2)
                    }
                }
                .padding(.horizontal, 2)
            }
            .onChange(of: guesses.count) { _, _ in withAnimation { proxy.scrollTo("keys", anchor: .top) } }
            .task {
                try? await Task.sleep(for: .milliseconds(150))
                proxy.scrollTo("keys", anchor: .top)
            }
        }
        .navigationTitle("Palabro")
        .wClock(puzzle.id, running: !finished, elapsed: $elapsed)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            guesses = progress.found(puzzle.id).filter { $0.count == 5 }
            elapsed = progress.elapsed(puzzle.id)
            #if DEBUG
            // Capturas: QW_WORDLE_GUESSES=CASAS,PERRO intentos ya hechos; QW_WORDLE_TYPED=LO lo que va escrito.
            let env = ProcessInfo.processInfo.environment
            if guesses.isEmpty, let g = env["QW_WORDLE_GUESSES"] { guesses = g.split(separator: ",").map(String.init) }
            if let t = env["QW_WORDLE_TYPED"] { typed = t }
            #endif
        }
    }

    private var grid: some View {
        VStack(spacing: 3) {
            ForEach(0..<Self.rows, id: \.self) { row in
                HStack(spacing: 3) {
                    let word = row < guesses.count ? guesses[row] : (row == guesses.count && !finished ? typed : "")
                    let marks = row < guesses.count ? WordlePuzzle.evaluate(word, answer: puzzle.answer) : []
                    ForEach(0..<5, id: \.self) { col in
                        let letter = col < word.count ? String(Array(word)[col]) : ""
                        WTile(fill: marks.isEmpty ? WTheme.fill : color(marks[col]), radius: 4) {
                            Text(letter).font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .frame(width: 26, height: 24)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(rowLabel(row))
            }
        }
    }

    /// Lo mejor que se sabe de cada letra: bien > en otro sitio > no está. Sin entrada = sin probar.
    private var letterStates: [Character: LetterResult] {
        var states: [Character: LetterResult] = [:]
        func rank(_ r: LetterResult) -> Int { r == .correct ? 2 : (r == .present ? 1 : 0) }
        for g in guesses {
            for (letter, mark) in zip(g, WordlePuzzle.evaluate(g, answer: puzzle.answer)) {
                if let old = states[letter], rank(old) >= rank(mark) { continue }
                states[letter] = mark
            }
        }
        return states
    }

    private var typedStrip: some View {
        HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { i in
                let letter = i < typed.count ? String(Array(typed)[i]) : ""
                Text(letter).font(.system(size: 15, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 20)
                    .overlay(alignment: .bottom) {
                        Capsule().fill(i == typed.count ? WTheme.ink : WTheme.inkSecondary.opacity(0.4)).frame(height: 2)
                    }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 10)   // bajo la hora y el botón de volver
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(typed.isEmpty ? AppLanguage.text("Sin letras", "No letters") : typed)
    }

    private var keyRows: [[String]] {
        let letters = (english ? "ABCDEFGHIJKLMNOPQRSTUVWXYZ" : "ABCDEFGHIJKLMNÑOPQRSTUVWXYZ").map(String.init)
        var rows = stride(from: 0, to: letters.count, by: 7).map { Array(letters[$0..<min($0 + 7, letters.count)]) }
        rows[rows.count - 1].append("⌫")
        return rows
    }

    private var keyboard: some View {
        let states = letterStates
        return VStack(spacing: 2) {
            ForEach(keyRows, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(row, id: \.self) { key in
                        if key == "⌫" {
                            Button { if !typed.isEmpty { typed.removeLast(); WHaptics.tick() } } label: {
                                Image(systemName: "delete.left").font(.system(size: 12, weight: .bold))
                                    .frame(maxWidth: .infinity, minHeight: 22)
                                    .background(WTheme.surface, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(AppLanguage.text("Borrar", "Delete"))
                        } else {
                            letterKey(key, state: states[Character(key)])
                        }
                    }
                }
            }
            Button { submit(typed) } label: {
                Text(AppLanguage.text("Probar", "Enter")).font(.system(size: 14, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 26)
                    .background(typed.count == 5 ? WTheme.wCorrect : WTheme.surface, in: Capsule())
                    .foregroundStyle(typed.count == 5 ? Color.white : WTheme.inkSecondary)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }

    private func letterKey(_ key: String, state: LetterResult?) -> some View {
        Button {
            guard typed.count < 5 else { WHaptics.warning(); return }
            typed.append(key); WHaptics.tick()
        } label: {
            Text(key).font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 22)
                .foregroundStyle(state == .absent ? WTheme.ink.opacity(0.35) : WTheme.ink)
                .background(state.map(color) ?? WTheme.fill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key + (state.map { ", " + stateLabel($0) } ?? ""))
    }

    private func stateLabel(_ r: LetterResult) -> String {
        switch r {
        case .correct: return AppLanguage.text("bien", "correct")
        case .present: return AppLanguage.text("en otro sitio", "elsewhere")
        case .absent: return AppLanguage.text("no está", "absent")
        }
    }

    private func color(_ r: LetterResult) -> Color {
        switch r {
        case .correct: return WTheme.wCorrect
        case .present: return WTheme.wPresent
        case .absent: return WTheme.wAbsent
        }
    }

    private func rowLabel(_ row: Int) -> String {
        guard row < guesses.count else { return AppLanguage.text("Fila \(row + 1) vacía", "Row \(row + 1) empty") }
        let word = guesses[row]
        let marks = WordlePuzzle.evaluate(word, answer: puzzle.answer)
        let parts = zip(word, marks).map { letter, mark -> String in
            switch mark {
            case .correct: return "\(letter) " + AppLanguage.text("bien", "correct")
            case .present: return "\(letter) " + AppLanguage.text("en otro sitio", "elsewhere")
            case .absent: return "\(letter) " + AppLanguage.text("no está", "absent")
            }
        }
        return parts.joined(separator: ", ")
    }

    /// Mayúsculas y sin tildes, pero la Ñ se conserva (es letra propia en el diccionario).
    static func normalize(_ raw: String) -> String {
        String(raw.uppercased().compactMap { ch -> Character? in
            if ch == "Ñ" { return ch }
            let folded = String(ch).folding(options: .diacriticInsensitive, locale: Locale(identifier: "es"))
            return folded.first.flatMap { $0.isLetter ? $0 : nil }
        })
    }

    private func submit(_ raw: String) {
        let word = Self.normalize(raw)
        guard !finished else { return }
        guard word.count == 5 else {
            notice = WNotice(text: AppLanguage.text("Tienen que ser 5 letras", "It must be 5 letters"), kind: .error)
            WHaptics.error(); return
        }
        guard (english ? EnglishPuzzleLexicon.wordSet : PuzzleLexicon.wordSet).contains(word) else {
            notice = WNotice(text: AppLanguage.text("«\(word)» no vale", "“\(word)” isn't a word"), kind: .error)
            WHaptics.error(); return
        }
        guard !guesses.contains(word) else {
            notice = WNotice(text: AppLanguage.text("Ya la probaste", "Already tried"), kind: .info)
            WHaptics.warning(); return
        }
        typed = ""
        withAnimation(.snappy) { guesses.append(word) }
        progress.setFound(puzzle.id, guesses)
        if finished {
            progress.setElapsed(puzzle.id, elapsed)
            progress.recordTime(TimeInterval(elapsed), kind: .wordle, puzzleID: puzzle.id)
            progress.markDone(puzzle.id)
            progress.noteDayIfComplete()
            won ? WHaptics.success() : WHaptics.error()
        } else {
            WHaptics.tick()
        }
    }
}
