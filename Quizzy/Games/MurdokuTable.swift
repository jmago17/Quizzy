#if os(iOS)
//
//  MurdokuTable.swift — Kuizzy
//  Tabla «quién llevaba qué» de Sabueso Medio y Difícil (2026-12-26). Al retirar Elemental se perdió, y sin ella
//  no había dónde apuntar que Elías llevaba la llave sin saber aún en qué casilla estaba.
//

import SwiftUI

/// Lo que se sabe de cada pareja: lo que apunta el jugador y lo que ya se deduce de eso y del mapa.
struct MurdokuCarryNotes: Equatable {
    struct Pair: Hashable { let person, item: Int }
    enum Mark: Equatable { case yes, no }

    /// Solo lo apuntado a mano. Lo demás se calcula, así que no se puede quedar viejo.
    var marks: [Pair: Mark] = [:]

    /// Toque: vacío → no → sí → vacío.
    mutating func cycle(_ pair: Pair) {
        switch marks[pair] {
        case nil: marks[pair] = .no
        case .no: marks[pair] = .yes
        case .yes: marks[pair] = nil
        }
    }

    /// Lo que dice el mapa: colocados en la misma casilla, sí; en casillas distintas, o con la de uno ocupada por otro, no.
    static func fromMap(_ pair: Pair, people: [Int: GridCell], items: [Int: GridCell]) -> Mark? {
        if let a = people[pair.person], let b = items[pair.item] { return a == b ? .yes : .no }
        if let a = people[pair.person], items.values.contains(a) { return .no }
        if let b = items[pair.item], people.values.contains(b) { return .no }
        return nil
    }

    /// Lo que se ve en la casilla. `byHand`: lo puso el jugador. `clash`: contradice al mapa o hay dos «sí» en la fila o la columna.
    func shown(_ pair: Pair, people: [Int: GridCell], items: [Int: GridCell]) -> (mark: Mark?, byHand: Bool, clash: Bool) {
        let map = Self.fromMap(pair, people: people, items: items)
        func yes(_ other: Pair) -> Bool { marks[other] == .yes || Self.fromMap(other, people: people, items: items) == .yes }
        let rival = (0..<5).contains { ($0 != pair.item && yes(Pair(person: pair.person, item: $0)))
            || ($0 != pair.person && yes(Pair(person: $0, item: pair.item))) }
        if let mine = marks[pair] { return (mine, true, (map != nil && map != mine) || (mine == .yes && rival)) }
        return (map ?? (rival ? .no : nil), false, false)
    }

    // Se guarda con las demás anotaciones de la partida: "t<persona>-<objeto>" = "1" (sí) o "0" (no).
    init(stored: [String: String] = [:]) {
        for person in 0..<5 {
            for item in 0..<5 {
                if let value = stored["t\(person)-\(item)"] { marks[Pair(person: person, item: item)] = value == "1" ? .yes : .no }
            }
        }
    }
    var stored: [String: String] {
        Dictionary(uniqueKeysWithValues: marks.map { ("t\($0.key.person)-\($0.key.item)", $0.value == .yes ? "1" : "0") })
    }
}

struct MurdokuTableCard: View {
    let puzzle: MurdokuPuzzle
    let notes: MurdokuCarryNotes
    let people: [Int: GridCell]
    let items: [Int: GridCell]
    let tap: (MurdokuCarryNotes.Pair) -> Void

    private func t(_ es: String, _ en: String) -> String { puzzle.language == .english ? en : es }

    var body: some View {
        MurdokuCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(t("Quién llevaba qué", "Who carried what"))
                    .font(.title3.weight(.medium))
                    .foregroundStyle(MurdokuTheme.text)
                    .accessibilityAddTraits(.isHeader)
                // Filas con columna de nombres fija, no `Grid`: con él la tabla salía más ancha que la pantalla.
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Color.clear.frame(width: 88, height: 1)
                        ForEach(puzzle.items.indices, id: \.self) { item in
                            VStack(spacing: 2) {
                                MurdokuItemTile(kind: puzzle.items[item].kind, size: 30)
                                Text(puzzle.items[item].shortName)
                                    .font(.caption2)
                                    .foregroundStyle(MurdokuTheme.textMuted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                            .frame(minWidth: 0, maxWidth: .infinity)
                            .accessibilityHidden(true)
                        }
                    }
                    ForEach(puzzle.suspects.indices, id: \.self) { person in
                        HStack(spacing: 4) {
                            HStack(spacing: 6) {
                                MurdokuAvatarTile(index: puzzle.cast[person], color: MurdokuTheme.suspects[person % MurdokuTheme.suspects.count], size: 30)
                                Text(puzzle.suspects[person])
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(MurdokuTheme.suspects[person % MurdokuTheme.suspects.count])
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(width: 88, alignment: .leading)
                            .accessibilityHidden(true)
                            ForEach(puzzle.items.indices, id: \.self) { box(.init(person: person, item: $0)) }
                        }
                    }
                }
                Text(t("Toca para apuntar × (no) o ✓ (sí). Lo que ya se sabe por el mapa sale solo, más tenue.",
                       "Tap to note × (no) or ✓ (yes). What the map already tells you appears by itself, dimmed."))
                    .font(.footnote)
                    .foregroundStyle(MurdokuTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func box(_ pair: MurdokuCarryNotes.Pair) -> some View {
        let (mark, byHand, clash) = notes.shown(pair, people: people, items: items)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let color = clash ? MurdokuTheme.coral : mark == .yes ? MurdokuTheme.badge : MurdokuTheme.textMuted
        return Button { tap(pair) } label: {
            ZStack {
                shape.fill(mark == .yes || clash ? color.opacity(byHand ? 0.28 : 0.14) : MurdokuTheme.controlTrack)
                if let mark {
                    Image(systemName: mark == .yes ? "checkmark" : "xmark")
                        .font(.system(size: mark == .yes ? 19 : 15, weight: .bold))
                        .foregroundStyle(color)
                        .opacity(byHand ? 1 : 0.45)
                }
            }
            .overlay { shape.strokeBorder(clash ? MurdokuTheme.coral : MurdokuTheme.cardBorder, lineWidth: 1) }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: MurdokuTheme.minTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(puzzle.suspects[pair.person]), \(puzzle.items[pair.item].name)")
        .accessibilityValue((mark == .yes ? t("Sí", "Yes") : mark == .no ? t("No", "No") : t("Sin apuntar", "Not noted"))
                            + (clash ? t(", no encaja con lo demás", ", conflicts with the rest") : ""))
    }
}
#endif
